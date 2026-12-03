/** Identity attached to a request by AccessTokenGuard. */
export interface AuthContext {
  userId: string;
  /** The device (session) the access token was issued to. */
  deviceId: string;
}

export interface AuthenticatedRequest {
  headers: { authorization?: string };
  auth?: AuthContext;
}
