import type { StoryGroupDto } from './dto/story-response.dto.js';

/**
 * The order of the rail: connections before the district, people with
 * something new before people already watched, the most recent first.
 */
export function orderGroups(groups: StoryGroupDto[]): StoryGroupDto[] {
  const latest = (group: StoryGroupDto) =>
    group.stories.at(-1)?.createdAt ?? '';
  return [...groups].sort(
    (a, b) =>
      Number(b.connected) - Number(a.connected) ||
      Number(b.hasUnseen) - Number(a.hasUnseen) ||
      latest(b).localeCompare(latest(a)),
  );
}
