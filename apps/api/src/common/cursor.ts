/** A position in a list ordered by creation time, then id. */
export interface PageCursor {
  createdAt: Date;
  id: string;
}

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

export function encodeCursor(row: PageCursor): string {
  return Buffer.from(`${row.createdAt.toISOString()}|${row.id}`).toString(
    'base64url',
  );
}

/** Null when `cursor` was not produced by [encodeCursor]. */
export function decodeCursor(cursor: string): PageCursor | null {
  const [time, id, ...rest] = Buffer.from(cursor, 'base64url')
    .toString('utf8')
    .split('|');
  const createdAt = new Date(time ?? '');
  if (
    rest.length > 0 ||
    id === undefined ||
    !UUID.test(id) ||
    Number.isNaN(createdAt.getTime())
  ) {
    return null;
  }
  return { createdAt, id };
}
