import type { MigrationInterface, QueryRunner } from 'typeorm';

export class CreateNotifications1797300000000 implements MigrationInterface {
  name = 'CreateNotifications1797300000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    // One row is one line in the recipient's notification centre. Likes on
    // the same post share a row; who caused it is in notification_actors.
    // The row goes away with whatever it is about.
    await queryRunner.query(`
      CREATE TABLE notifications (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        user_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        type varchar(32) NOT NULL,
        group_key varchar(120) NOT NULL,
        post_id uuid REFERENCES posts (id) ON DELETE CASCADE,
        comment_id uuid REFERENCES comments (id) ON DELETE CASCADE,
        request_id uuid REFERENCES connections (id) ON DELETE CASCADE,
        preview varchar(140),
        read_at timestamptz,
        pushed_at timestamptz,
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz(3) NOT NULL DEFAULT now(),
        CONSTRAINT uq_notifications_group UNIQUE (user_id, group_key),
        CONSTRAINT chk_notifications_type CHECK (type IN (
          'connection_request', 'connection_accepted',
          'like', 'comment', 'share'
        ))
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_notifications_feed ON notifications (user_id, updated_at DESC, id DESC)',
    );
    await queryRunner.query(`
      CREATE TABLE notification_actors (
        notification_id uuid NOT NULL
          REFERENCES notifications (id) ON DELETE CASCADE,
        actor_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        created_at timestamptz NOT NULL DEFAULT now(),
        PRIMARY KEY (notification_id, actor_id)
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_notification_actors_actor ON notification_actors (actor_id)',
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query('DROP TABLE notification_actors');
    await queryRunner.query('DROP TABLE notifications');
  }
}
