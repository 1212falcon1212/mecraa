import type { StoryGroupDto } from './dto/story-response.dto.js';
import { orderGroups } from './story-rail.js';

function group(
  username: string,
  connected: boolean,
  hasUnseen: boolean,
  createdAt: string,
): StoryGroupDto {
  return {
    author: { id: username, username, displayName: null, avatarUrl: null },
    connected,
    hasUnseen,
    stories: [{ createdAt } as StoryGroupDto['stories'][number]],
  };
}

describe('orderGroups', () => {
  it('puts connections first, then unseen, then the most recent', () => {
    const ordered = orderGroups([
      group('district_new', false, true, '2026-12-08T12:00:00.000Z'),
      group('friend_seen', true, false, '2026-12-08T13:00:00.000Z'),
      group('friend_old', true, true, '2026-12-08T09:00:00.000Z'),
      group('friend_new', true, true, '2026-12-08T11:00:00.000Z'),
      group('district_seen', false, false, '2026-12-08T14:00:00.000Z'),
    ]);

    expect(ordered.map((entry) => entry.author.username)).toEqual([
      'friend_new',
      'friend_old',
      'friend_seen',
      'district_new',
      'district_seen',
    ]);
  });
});
