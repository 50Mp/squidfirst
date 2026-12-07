import { OrderError } from './orders.js';

const channels = {
  recommendations: ['push', 'in_app', 'email'],
  rewards: ['push', 'in_app', 'email'],
  community: ['push', 'in_app'],
  news: ['push', 'in_app', 'email'],
  marketing: ['push', 'email'],
} as const;

type Category = keyof typeof channels;
type Channel = (typeof channels)[Category][number];
type DeliverySetting = { enabled: boolean; channels: Channel[] };
export type BuyerNotificationPreferences = Record<Category, DeliverySetting> & {
  quiet_hours: boolean;
};

export function notificationDefaults(): BuyerNotificationPreferences {
  return {
    recommendations: { enabled: true, channels: ['push', 'in_app'] },
    rewards: { enabled: true, channels: ['push', 'in_app'] },
    community: { enabled: true, channels: ['push', 'in_app'] },
    news: { enabled: false, channels: [] },
    marketing: { enabled: false, channels: [] },
    quiet_hours: true,
  };
}

function object(value: unknown): Record<string, unknown> {
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw new OrderError(400, 'Invalid notification preferences');
  }
  return value as Record<string, unknown>;
}

export function parseNotificationPreferences(input: unknown): BuyerNotificationPreferences {
  const prefs = object(input);
  if (Object.keys(prefs).length !== 6 || typeof prefs.quiet_hours !== 'boolean') {
    throw new OrderError(400, 'Invalid notification preferences');
  }

  function delivery(category: Category): DeliverySetting {
    const setting = object(Object.hasOwn(prefs, category) ? prefs[category] : null);
    const allowed: readonly Channel[] = channels[category];
    const selected: unknown = setting.channels;
    if (Object.keys(setting).length !== 2 || typeof setting.enabled !== 'boolean' ||
        !Array.isArray(selected) || selected.length > allowed.length ||
        new Set(selected).size !== selected.length || selected.some(value => !allowed.includes(value))) {
      throw new OrderError(400, 'Invalid notification category or channel');
    }
    return { enabled: setting.enabled, channels: allowed.filter(channel => selected.includes(channel)) };
  }

  return {
    recommendations: delivery('recommendations'), rewards: delivery('rewards'),
    community: delivery('community'), news: delivery('news'), marketing: delivery('marketing'),
    quiet_hours: prefs.quiet_hours,
  };
}
