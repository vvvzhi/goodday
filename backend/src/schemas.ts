import { z } from 'zod';

export const epochMillis = z.number().int().min(0).max(9_007_199_254_740_991);
export const entityId = z.string().min(1).max(64);
export const ianaTimezone = z.string().min(3).max(64).refine((value) => !value.includes(' '), 'timezone must not contain spaces');
export const dateOnly = z.string().regex(/^\d{4}-\d{2}-\d{2}$/);
export const hexColor = z.string().regex(/^#[0-9A-Fa-f]{6}$/);
export const revNumber = z.number().int().positive();

export const reminderSchema = z
  .object({
    id: z.string().min(1).max(64),
    minutesBefore: z.number().int().min(0).max(40320),
    enabled: z.boolean(),
  })
  .strict();

/* ------------------------------------------------------------------ payloads */
/* Payloads are what a client sends inside `SyncOp.data`; `id` is optional and must
   match `SyncOp.id` when present, `rev`/`deletedAt` are server-owned and ignored. */

const createdAt = epochMillis;
const updatedAt = epochMillis;

export const calendarPayloadSchema = z
  .object({
    id: entityId.optional(),
    name: z.string().min(1).max(120),
    color: hexColor,
    sortOrder: z.number().int().min(-10000).max(10000).default(0),
    isVisible: z.boolean().default(true),
    isDefault: z.boolean().default(false),
    createdAt,
    updatedAt,
  })
  .strict();

export const eventPayloadSchema = z
  .object({
    id: entityId.optional(),
    calendarId: entityId,
    title: z.string().max(500),
    description: z.string().max(20000).nullable().optional(),
    location: z.string().max(500).nullable().optional(),
    startUtc: epochMillis,
    endUtc: epochMillis,
    timezone: ianaTimezone,
    isAllDay: z.boolean(),
    allDayStartDate: dateOnly.nullable().optional(),
    allDayEndDate: dateOnly.nullable().optional(),
    rrule: z.string().min(6).max(512).nullable().optional(),
    tagIds: z.array(entityId).max(32),
    reminders: z.array(reminderSchema).max(8),
    status: z.enum(['confirmed', 'tentative', 'cancelled']).default('confirmed'),
    createdAt,
    updatedAt,
    deletedAt: epochMillis.nullable().optional(),
  })
  .strict()
  .superRefine((value, ctx) => {
    if (value.endUtc < value.startUtc) {
      ctx.addIssue({ code: z.ZodIssueCode.custom, path: ['endUtc'], message: 'endUtc must be >= startUtc' });
    }
    if (value.isAllDay && (value.allDayStartDate === undefined || value.allDayEndDate === undefined || value.allDayStartDate === null || value.allDayEndDate === null)) {
      ctx.addIssue({ code: z.ZodIssueCode.custom, path: ['allDayStartDate'], message: 'all-day events require allDayStartDate/allDayEndDate' });
    }
  });

export const overridePayloadSchema = z
  .object({
    id: entityId.optional(),
    eventId: entityId,
    occurrenceStartUtc: epochMillis,
    kind: z.enum(['modified', 'deleted']),
    isAllDay: z.boolean().default(false),
    title: z.string().max(500).nullable().optional(),
    description: z.string().max(20000).nullable().optional(),
    location: z.string().max(500).nullable().optional(),
    startUtc: epochMillis.nullable().optional(),
    endUtc: epochMillis.nullable().optional(),
    timezone: ianaTimezone.nullable().optional(),
    allDayStartDate: dateOnly.nullable().optional(),
    allDayEndDate: dateOnly.nullable().optional(),
    reminders: z.array(reminderSchema).max(8).optional(),
    createdAt,
    updatedAt,
  })
  .strict()
  .superRefine((value, ctx) => {
    if (value.kind !== 'modified') return;
    if (value.startUtc === null || value.startUtc === undefined || value.endUtc === null || value.endUtc === undefined) {
      ctx.addIssue({ code: z.ZodIssueCode.custom, path: ['startUtc'], message: 'modified overrides need a full time snapshot' });
      return;
    }
    if (value.endUtc < value.startUtc) {
      ctx.addIssue({ code: z.ZodIssueCode.custom, path: ['endUtc'], message: 'endUtc must be >= startUtc' });
    }
    if (value.title === null || value.title === undefined) {
      ctx.addIssue({ code: z.ZodIssueCode.custom, path: ['title'], message: 'modified overrides need a title snapshot' });
    }
    if (value.timezone === null || value.timezone === undefined) {
      ctx.addIssue({ code: z.ZodIssueCode.custom, path: ['timezone'], message: 'modified overrides need a timezone snapshot' });
    }
  });

export const tagPayloadSchema = z
  .object({
    id: entityId.optional(),
    name: z.string().min(1).max(40),
    color: hexColor,
    createdAt,
    updatedAt,
  })
  .strict();

export type CalendarPayload = z.infer<typeof calendarPayloadSchema>;
export type EventPayload = z.infer<typeof eventPayloadSchema>;
export type OverridePayload = z.infer<typeof overridePayloadSchema>;
export type TagPayload = z.infer<typeof tagPayloadSchema>;
export type EntityPayload = CalendarPayload | EventPayload | OverridePayload | TagPayload;

/* ------------------------------------------------------------------- sync in */

export const entityTypeSchema = z.enum(['calendar', 'event', 'event_override', 'tag']);

export const syncOpSchema = z
  .object({
    clientOpId: z.string().min(8).max(64),
    entity: entityTypeSchema,
    op: z.enum(['upsert', 'delete']),
    id: entityId,
    baseRev: revNumber.nullable(),
    clientUpdatedAt: epochMillis,
    data: z.unknown().optional(),
  })
  .strict();

export const pushRequestSchema = z
  .object({
    deviceId: entityId,
    atomic: z.boolean().default(false),
    ops: z.array(syncOpSchema).min(1).max(200),
  })
  .strict();

export const entityPayloadSchemas = {
  calendar: calendarPayloadSchema,
  event: eventPayloadSchema,
  event_override: overridePayloadSchema,
  tag: tagPayloadSchema,
} as const;

export type SyncOp = z.infer<typeof syncOpSchema>;
export type PushRequest = z.infer<typeof pushRequestSchema>;

/* ------------------------------------------------------------------ auth in */

export const deviceRegistrationSchema = z
  .object({
    id: entityId,
    name: z.string().min(1).max(64),
    platform: z.enum(['windows', 'android']),
    appVersion: z.string().max(32).optional(),
  })
  .strict();

export const registerRequestSchema = z
  .object({
    email: z.string().email().max(320),
    password: z.string().min(8).max(128),
    device: deviceRegistrationSchema,
    defaultTimezone: ianaTimezone.optional(),
  })
  .strict();

export const loginRequestSchema = z
  .object({
    email: z.string().email().max(320),
    password: z.string().min(8).max(128),
    device: deviceRegistrationSchema,
  })
  .strict();

export const refreshRequestSchema = z
  .object({
    refreshToken: z.string().min(16).max(4096),
    deviceId: entityId.optional(),
  })
  .strict();

export const logoutRequestSchema = z
  .object({ refreshToken: z.string().min(16).max(4096) })
  .strict();

export const patchMeRequestSchema = z
  .object({
    displayName: z.string().max(64).nullable().optional(),
    defaultTimezone: ianaTimezone.optional(),
  })
  .strict();

/* ----------------------------------------------------------------- sync out */

export const calendarDocSchema = z.object({
  id: z.string(),
  name: z.string(),
  color: z.string(),
  sortOrder: z.number(),
  isVisible: z.boolean(),
  isDefault: z.boolean(),
  createdAt: z.number(),
  updatedAt: z.number(),
  deletedAt: z.number().nullable(),
});

export const tagDocSchema = z.object({
  id: z.string(),
  name: z.string(),
  color: z.string(),
  createdAt: z.number(),
  updatedAt: z.number(),
  deletedAt: z.number().nullable(),
});

export const eventDocSchema = z.object({
  id: z.string(),
  calendarId: z.string(),
  title: z.string(),
  description: z.string().nullable(),
  location: z.string().nullable(),
  startUtc: z.number(),
  endUtc: z.number(),
  timezone: z.string(),
  isAllDay: z.boolean(),
  allDayStartDate: z.string().nullable(),
  allDayEndDate: z.string().nullable(),
  rrule: z.string().nullable(),
  tagIds: z.array(z.string()),
  reminders: z.array(reminderSchema),
  status: z.enum(['confirmed', 'tentative', 'cancelled']),
  createdAt: z.number(),
  updatedAt: z.number(),
  deletedAt: z.number().nullable(),
});

export const overrideDocSchema = z.object({
  id: z.string(),
  eventId: z.string(),
  occurrenceStartUtc: z.number(),
  kind: z.enum(['modified', 'deleted']),
  isAllDay: z.boolean(),
  title: z.string().nullable(),
  description: z.string().nullable(),
  location: z.string().nullable(),
  startUtc: z.number().nullable(),
  endUtc: z.number().nullable(),
  timezone: z.string().nullable(),
  allDayStartDate: z.string().nullable(),
  allDayEndDate: z.string().nullable(),
  reminders: z.array(reminderSchema),
  createdAt: z.number(),
  updatedAt: z.number(),
  deletedAt: z.number().nullable(),
});

const changeBase = { id: z.string(), rev: z.number().int(), deleted: z.boolean() };

export const changeDocSchema = z.discriminatedUnion('entity', [
  z.object({ entity: z.literal('calendar'), ...changeBase, data: calendarDocSchema.nullable() }),
  z.object({ entity: z.literal('event'), ...changeBase, data: eventDocSchema.nullable() }),
  z.object({ entity: z.literal('event_override'), ...changeBase, data: overrideDocSchema.nullable() }),
  z.object({ entity: z.literal('tag'), ...changeBase, data: tagDocSchema.nullable() }),
]);

export const pullResponseSchema = z.object({
  nextCursor: z.number().int().min(0),
  hasMore: z.boolean(),
  oldestAvailableRev: z.number().int().min(0),
  serverTime: z.number().int(),
  changes: z.array(changeDocSchema),
});

export const opResultSchema = z.object({
  clientOpId: z.string(),
  status: z.enum(['applied', 'duplicate', 'conflict', 'rejected']),
  rev: z.number().int().nullable(),
  currentRev: z.number().int().nullable(),
  serverDocument: z.unknown().nullable(),
  reason: z.string().nullable(),
});

export const pushResponseSchema = z.object({
  cursor: z.number().int().min(0),
  serverTime: z.number().int(),
  committed: z.boolean(),
  results: z.array(opResultSchema),
});

/* ------------------------------------------------------------------ auth out */

export const userDocSchema = z.object({
  id: z.string(),
  email: z.string(),
  displayName: z.string().nullable(),
  defaultTimezone: z.string(),
  createdAt: z.number(),
});

export const deviceDocSchema = z.object({
  id: z.string(),
  name: z.string(),
  platform: z.enum(['windows', 'android']),
  appVersion: z.string().nullable(),
  lastSeenAt: z.number(),
  createdAt: z.number(),
  revokedAt: z.number().nullable(),
});

export const authTokensSchema = z.object({
  accessToken: z.string(),
  refreshToken: z.string(),
  accessExpiresAt: z.number(),
  refreshExpiresAt: z.number(),
  user: userDocSchema,
  device: deviceDocSchema,
});

export const devicesResponseSchema = z.object({ devices: z.array(deviceDocSchema) });
export const eventsResponseSchema = z.object({ events: z.array(eventDocSchema) });
export const eventDetailResponseSchema = z.object({ event: eventDocSchema, overrides: z.array(overrideDocSchema) });
export const healthResponseSchema = z.object({ status: z.literal('ok'), serverTime: z.number() });
export const errorResponseSchema = z.object({
  code: z.string(),
  message: z.string(),
  details: z.record(z.unknown()).optional(),
});

export type UserDoc = z.infer<typeof userDocSchema>;
export type DeviceDoc = z.infer<typeof deviceDocSchema>;
export type EventDoc = z.infer<typeof eventDocSchema>;
export type CalendarDoc = z.infer<typeof calendarDocSchema>;
export type OverrideDoc = z.infer<typeof overrideDocSchema>;
export type TagDoc = z.infer<typeof tagDocSchema>;
export type ChangeDoc = z.infer<typeof changeDocSchema>;
export type OpResult = z.infer<typeof opResultSchema>;
