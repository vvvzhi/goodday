export type ErrorCode =
  | 'bad_request'
  | 'unauthorized'
  | 'token_expired'
  | 'token_invalid'
  | 'token_revoked'
  | 'forbidden'
  | 'not_found'
  | 'conflict'
  | 'device_limit_exceeded'
  | 'cursor_too_old'
  | 'payload_too_large'
  | 'rrule_rejected'
  | 'internal';

export class ApiError extends Error {
  override readonly name = 'ApiError';

  constructor(
    readonly code: ErrorCode,
    readonly status: number,
    message: string,
    readonly details?: Record<string, unknown>,
  ) {
    super(message);
  }

  static badRequest(message: string, details?: Record<string, unknown>): ApiError {
    return new ApiError('bad_request', 400, message, details);
  }

  static unauthorized(message = 'missing_or_invalid_token'): ApiError {
    return new ApiError('unauthorized', 401, message);
  }

  static notFound(message = 'not_found'): ApiError {
    return new ApiError('not_found', 404, message);
  }

  static conflict(message: string, details?: Record<string, unknown>): ApiError {
    return new ApiError('conflict', 409, message, details);
  }

  static payloadTooLarge(message = 'payload_too_large'): ApiError {
    return new ApiError('payload_too_large', 413, message);
  }

  static internal(message = 'internal_error'): ApiError {
    return new ApiError('internal', 500, message);
  }

  toJSON(): { code: ErrorCode; message: string; details?: Record<string, unknown> } {
    return this.details ? { code: this.code, message: this.message, details: this.details } : { code: this.code, message: this.message };
  }
}
