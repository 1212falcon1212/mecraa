import { Logger } from '@nestjs/common';

/** Outbound SMS. A real provider implements this once one is chosen. */
export abstract class SmsSender {
  abstract send(phone: string, message: string): Promise<void>;
}

/**
 * Development stand-in: writes the message to the API log instead of sending
 * it, so the verification code can be read from the terminal.
 */
export class LogSmsSender extends SmsSender {
  private readonly logger = new Logger('SMS');

  send(phone: string, message: string): Promise<void> {
    this.logger.warn(`[not sent] to ${phone}: ${message}`);
    return Promise.resolve();
  }
}
