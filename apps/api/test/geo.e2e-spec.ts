import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types.js';
import { DataSource } from 'typeorm';
import { AppModule } from './../src/app.module.js';
import { configureApp } from './../src/app.setup.js';
import { SmsSender } from './../src/auth/sms/sms-sender.js';
import { readDistrictData } from './../src/geo/district-data.js';
import {
  EXPECTED_DISTRICT_COUNT,
  importDistricts,
} from './../src/geo/district-import.js';

class CapturingSmsSender extends SmsSender {
  readonly codes = new Map<string, string>();

  send(phone: string, message: string): Promise<void> {
    this.codes.set(phone, /\d{6}/.exec(message)?.[0] ?? '');
    return Promise.resolve();
  }
}

interface DistrictBody {
  id: number;
  name: string;
  provinceCode: number;
  provinceName: string;
}

// Fixture districts live in the Gulf of Guinea, far from any real district,
// under a province code that does not exist, so the tests behave the same
// whether or not the real data has been imported.
const FIXTURE_PROVINCE = 9999;
const square = (west: number, south: number, size: number) => ({
  type: 'Polygon',
  coordinates: [
    [
      [west, south],
      [west + size, south],
      [west + size, south + size],
      [west, south + size],
      [west, south],
    ],
  ],
});

describe('Geo (e2e)', () => {
  let app: INestApplication<App>;
  let dataSource: DataSource;
  const sms = new CapturingSmsSender();
  const usedPhones: string[] = [];

  const http = () => request(app.getHttpServer());

  async function signIn(): Promise<{ token: string; userId: string }> {
    const subscriber = Math.floor(Math.random() * 1e7)
      .toString()
      .padStart(7, '0');
    const phone = `+90500${subscriber}`;
    usedPhones.push(phone);
    await http().post('/auth/otp/request').send({ phone }).expect(200);
    const response = await http()
      .post('/auth/otp/verify')
      .send({ phone, code: sms.codes.get(phone) })
      .expect(200);
    const body = response.body as {
      accessToken: string;
      user: { id: string; district: unknown };
    };
    expect(body.user.district).toBeNull();
    return { token: body.accessToken, userId: body.user.id };
  }

  const setDistrict = (token: string, body: object) =>
    http()
      .put('/users/me/district')
      .set('Authorization', `Bearer ${token}`)
      .send(body);

  beforeAll(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    })
      .overrideProvider(SmsSender)
      .useValue(sms)
      .compile();

    app = moduleFixture.createNestApplication();
    configureApp(app);
    await app.init();
    dataSource = app.get(DataSource);

    await importDistricts(dataSource, {
      features: [
        {
          properties: {
            name: 'Çınar',
            provinceCode: FIXTURE_PROVINCE,
            provinceName: 'E2E',
          },
          geometry: square(0, 0, 0.1),
        },
        {
          properties: {
            name: 'Cevizli',
            provinceCode: FIXTURE_PROVINCE,
            provinceName: 'E2E',
          },
          geometry: square(0.1, 0, 0.1),
        },
      ],
    });
  });

  afterAll(async () => {
    await dataSource.query('DELETE FROM users WHERE phone = ANY($1)', [
      usedPhones,
    ]);
    await dataSource.query('DELETE FROM districts WHERE province_code = $1', [
      FIXTURE_PROVINCE,
    ]);
    await app.close();
  });

  describe('PUT /users/me/district', () => {
    it('requires a session', async () => {
      await http()
        .put('/users/me/district')
        .send({ latitude: 0.05, longitude: 0.05 })
        .expect(401);
    });

    it('resolves a position to the district that contains it', async () => {
      const { token } = await signIn();

      const response = await setDistrict(token, {
        latitude: 0.05,
        longitude: 0.15,
      }).expect(200);

      expect(response.body).toMatchObject({
        name: 'Cevizli',
        provinceCode: FIXTURE_PROVINCE,
        provinceName: 'E2E',
      });

      const me = await http()
        .get('/users/me')
        .set('Authorization', `Bearer ${token}`)
        .expect(200);
      expect((me.body as { district: DistrictBody }).district).toEqual(
        response.body,
      );
    });

    it('keeps only the district, never the coordinates', async () => {
      const { token, userId } = await signIn();
      const latitude = 0.0512345;
      const longitude = 0.0467891;

      await setDistrict(token, { latitude, longitude }).expect(200);

      const columns: { column_name: string }[] = await dataSource.query(
        `SELECT column_name FROM information_schema.columns
         WHERE table_name = 'users'`,
      );
      expect(columns.map((c) => c.column_name).sort()).toEqual([
        'account_type',
        'avatar_media_id',
        'bio',
        'created_at',
        'display_name',
        'district_id',
        'district_source',
        'district_updated_at',
        'email',
        'email_verified_at',
        'engagement_score',
        'failed_logins',
        'id',
        'locked_until',
        'network_count',
        'password_hash',
        'phone',
        'post_count',
        'show_presence',
        'status',
        'updated_at',
        'username',
      ]);

      const rows: { row: string; source: string }[] = await dataSource.query(
        `SELECT to_jsonb(users)::text AS row, district_source AS source
         FROM users WHERE id = $1`,
        [userId],
      );
      expect(rows[0].source).toBe('gps');
      expect(rows[0].row).not.toContain('0.0512');
      expect(rows[0].row).not.toContain('0.0467');
    });

    it('snaps a position just outside the boundary to the nearest district', async () => {
      const { token } = await signIn();

      // About 1.1 km west of Çınar's western edge.
      const response = await setDistrict(token, {
        latitude: 0.05,
        longitude: -0.01,
      }).expect(200);

      expect((response.body as DistrictBody).name).toBe('Çınar');
    });

    it('rejects a position far from every district', async () => {
      const { token, userId } = await signIn();

      // About 5.5 km west of the fixtures, in open sea.
      const response = await setDistrict(token, {
        latitude: 0.05,
        longitude: -0.05,
      }).expect(422);

      expect((response.body as { code: string }).code).toBe(
        'location_unsupported',
      );
      const rows: { district_id: number | null }[] = await dataSource.query(
        'SELECT district_id FROM users WHERE id = $1',
        [userId],
      );
      expect(rows[0].district_id).toBeNull();
    });

    it('accepts a district picked by hand and records it as manual', async () => {
      const { token, userId } = await signIn();
      const list = await http()
        .get(`/geo/provinces/${FIXTURE_PROVINCE}/districts`)
        .set('Authorization', `Bearer ${token}`)
        .expect(200);
      const cinar = (list.body as DistrictBody[]).find(
        (d) => d.name === 'Çınar',
      )!;

      const response = await setDistrict(token, {
        districtId: cinar.id,
      }).expect(200);

      expect(response.body).toEqual(cinar);
      const rows: { district_source: string }[] = await dataSource.query(
        'SELECT district_source FROM users WHERE id = $1',
        [userId],
      );
      expect(rows[0].district_source).toBe('manual');
    });

    it('replaces the previous district', async () => {
      const { token } = await signIn();
      await setDistrict(token, { latitude: 0.05, longitude: 0.05 }).expect(200);

      const response = await setDistrict(token, {
        latitude: 0.05,
        longitude: 0.15,
      }).expect(200);

      expect((response.body as DistrictBody).name).toBe('Cevizli');
    });

    it('responds 404 for an unknown district id', async () => {
      const { token } = await signIn();

      const response = await setDistrict(token, {
        districtId: 2147483000,
      }).expect(404);

      expect((response.body as { code: string }).code).toBe(
        'district_not_found',
      );
    });

    it.each([
      ['nothing', {}],
      ['latitude only', { latitude: 0.05 }],
      ['position and district', { latitude: 0, longitude: 0, districtId: 1 }],
      ['latitude out of range', { latitude: 91, longitude: 0 }],
      ['longitude out of range', { latitude: 0, longitude: 181 }],
      ['text coordinates', { latitude: '0.05', longitude: '0.05' }],
      ['unknown field', { latitude: 0, longitude: 0, accuracy: 5 }],
    ])('rejects %s', async (_label, body) => {
      const { token } = await signIn();

      await setDistrict(token, body).expect(400);
    });
  });

  describe('GET /geo/provinces', () => {
    it('requires a session', async () => {
      await http().get('/geo/provinces').expect(401);
      await http()
        .get(`/geo/provinces/${FIXTURE_PROVINCE}/districts`)
        .expect(401);
    });

    it('lists each province once', async () => {
      const { token } = await signIn();

      const response = await http()
        .get('/geo/provinces')
        .set('Authorization', `Bearer ${token}`)
        .expect(200);

      const provinces = response.body as { code: number; name: string }[];
      expect(provinces.filter((p) => p.code === FIXTURE_PROVINCE)).toEqual([
        { code: FIXTURE_PROVINCE, name: 'E2E' },
      ]);
    });

    it('lists the districts of a province in Turkish alphabetical order', async () => {
      const { token } = await signIn();

      const response = await http()
        .get(`/geo/provinces/${FIXTURE_PROVINCE}/districts`)
        .set('Authorization', `Bearer ${token}`)
        .expect(200);

      // "Ç" sorts after "C" in Turkish.
      expect((response.body as DistrictBody[]).map((d) => d.name)).toEqual([
        'Cevizli',
        'Çınar',
      ]);
    });

    it('returns an empty list for an unknown province and 400 for a bad code', async () => {
      const { token } = await signIn();

      const empty = await http()
        .get('/geo/provinces/9998/districts')
        .set('Authorization', `Bearer ${token}`)
        .expect(200);
      expect(empty.body).toEqual([]);

      await http()
        .get('/geo/provinces/abc/districts')
        .set('Authorization', `Bearer ${token}`)
        .expect(400);
    });
  });

  // Loads the bundled boundaries of Türkiye and checks well-known places,
  // so a broken data file or import fails here rather than in production.
  describe('bundled district data', () => {
    let token: string;

    beforeAll(async () => {
      const collection = readDistrictData();
      expect(collection.features).toHaveLength(EXPECTED_DISTRICT_COUNT);
      await importDistricts(dataSource, collection);
      // Importing twice must not duplicate anything.
      await importDistricts(dataSource, collection);
      ({ token } = await signIn());
    }, 120_000);

    it('holds every district of the 81 provinces exactly once', async () => {
      const rows: { districts: string; provinces: string }[] =
        await dataSource.query(
          `SELECT count(*) AS districts,
                  count(DISTINCT province_code) AS provinces
           FROM districts WHERE province_code <= 81`,
        );
      expect(Number(rows[0].districts)).toBe(EXPECTED_DISTRICT_COUNT);
      expect(Number(rows[0].provinces)).toBe(81);
    });

    it.each([
      ['Kadıköy ferry pier', 40.9927, 29.0237, 'Kadıköy', 'İstanbul'],
      ['Kızılay square', 39.9208, 32.8541, 'Çankaya', 'Ankara'],
      ['Konak square', 38.4189, 27.1287, 'Konak', 'İzmir'],
      ['Sivas city centre', 39.7505, 37.015, 'Merkez', 'Sivas'],
    ])(
      'resolves %s',
      async (_label, latitude, longitude, district, province) => {
        const response = await setDistrict(token, {
          latitude,
          longitude,
        }).expect(200);

        expect(response.body).toMatchObject({
          name: district,
          provinceName: province,
        });
      },
    );

    it.each([
      ['Paris', 48.8566, 2.3522],
      ['open Black Sea', 43.0, 34.0],
    ])('does not resolve %s', async (_label, latitude, longitude) => {
      await setDistrict(token, { latitude, longitude }).expect(422);
    });
  });
});
