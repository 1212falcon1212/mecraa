/** A user as shown next to something they made or in a list of people. */
export class UserSummaryDto {
  id: string;
  username: string;
  displayName: string | null;
  avatarUrl: string | null;
}
