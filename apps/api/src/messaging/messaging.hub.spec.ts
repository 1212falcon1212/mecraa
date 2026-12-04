import type { ConversationEvent } from './messaging.hub.js';
import { MessagingHub } from './messaging.hub.js';

const event = { type: 'conversation' } as ConversationEvent;

describe('MessagingHub', () => {
  it('sends an event to every socket of the user and to nobody else', () => {
    const hub = new MessagingHub();
    const phone = { send: vi.fn() };
    const tablet = { send: vi.fn() };
    const stranger = { send: vi.fn() };
    hub.add('a', phone);
    hub.add('a', tablet);
    hub.add('b', stranger);

    hub.emit('a', event);

    expect(phone.send).toHaveBeenCalledWith(JSON.stringify(event));
    expect(tablet.send).toHaveBeenCalledTimes(1);
    expect(stranger.send).not.toHaveBeenCalled();
  });

  it('forgets a socket once it is removed', () => {
    const hub = new MessagingHub();
    const phone = { send: vi.fn() };
    hub.add('a', phone);
    expect(hub.isOnline('a')).toBe(true);

    hub.remove('a', phone);
    hub.remove('a', phone);
    hub.emit('a', event);

    expect(hub.isOnline('a')).toBe(false);
    expect(phone.send).not.toHaveBeenCalled();
  });

  it('keeps going when one socket fails', () => {
    const hub = new MessagingHub();
    const broken = {
      send: vi.fn(() => {
        throw new Error('closing');
      }),
    };
    const healthy = { send: vi.fn() };
    hub.add('a', broken);
    hub.add('a', healthy);

    hub.emit('a', event);

    expect(healthy.send).toHaveBeenCalledTimes(1);
  });
});
