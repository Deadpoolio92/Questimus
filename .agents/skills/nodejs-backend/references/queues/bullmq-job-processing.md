# BullMQ Job Processing & Queue Architecture

> Production-ready BullMQ patterns for Redis-backed job queues, background task processing, and reliable async execution in Node.js / TypeScript.
> Queues are the backbone of scalable backend applications — they decouple services, smooth traffic spikes, and guarantee reliable asynchronous processing.

---

## 1. Core Capabilities

BullMQ provides enterprise-grade message queuing over Redis. Core capabilities include:

- **`bullmq-queues`**: Robust producer/consumer architecture with Redis Streams.
- **`job-scheduling` & `delayed-jobs`**: Execute tasks after an arbitrary time delay.
- **`repeatable-jobs`**: Cron-like recurring task scheduling managed in Redis.
- **`job-priorities`**: Prioritized job execution (lower numbers execute first).
- **`rate-limiting-jobs`**: Worker-level and queue-level rate limiting to protect downstream services.
- **`job-events`**: Real-time event notifications via Redis Pub/Sub (`QueueEvents`).
- **`worker-patterns`**: Sandboxed or concurrent worker processes with auto-stalled job recovery.
- **`flow-producers` & `job-dependencies`**: Parent-child execution trees and complex DAG job workflows.

---

## 2. Basic Queue Setup: Queue, Worker, QueueEvents

### Redis Connection Setup

BullMQ requires `ioredis` with specific settings (`maxRetriesPerRequest: null` is mandatory for blocking commands):

```typescript
// src/queues/connection.ts
import { RedisOptions } from 'ioredis';

export const redisConnection: RedisOptions = {
  host: process.env.REDIS_HOST || '127.0.0.1',
  port: Number(process.env.REDIS_PORT) || 6379,
  password: process.env.REDIS_PASSWORD || undefined,
  maxRetriesPerRequest: null, // Required by BullMQ workers
  enableReadyCheck: false,
};
```

### Queue Producer Setup

```typescript
// src/queues/email.queue.ts
import { Queue } from 'bullmq';
import { redisConnection } from './connection';

export interface SendEmailJobData {
  userId: string;
  templateId: string;
  recipientEmail: string;
  variables: Record<string, string>;
}

export const emailQueue = new Queue<SendEmailJobData>('email-queue', {
  connection: redisConnection,
  defaultJobOptions: {
    attempts: 3,
    backoff: {
      type: 'exponential',
      delay: 2000,
    },
    removeOnComplete: {
      count: 1000, // Keep last 1000 completed jobs for telemetry
      age: 24 * 3600, // Auto-purge completed jobs after 24 hours
    },
    removeOnFail: {
      count: 5000, // Retain failed jobs for triage
    },
  },
});
```

### Worker Consumer Setup with Graceful Shutdown

```typescript
// src/queues/email.worker.ts
import { Worker, Job } from 'bullmq';
import { redisConnection } from './connection';
import { SendEmailJobData } from './email.queue';

export const emailWorker = new Worker<SendEmailJobData>(
  'email-queue',
  async (job: Job<SendEmailJobData>) => {
    console.log(`Processing job ${job.id} for user ${job.data.userId}`);
    
    // Simulate email dispatch
    await sendTransactionalEmail(job.data);
    
    return { deliveredAt: new Date().toISOString() };
  },
  {
    connection: redisConnection,
    concurrency: 10, // Controlled concurrency
    limiter: {
      max: 50, // Max 50 jobs per second (rate limit external API)
      duration: 1000,
    },
  }
);

emailWorker.on('completed', (job: Job) => {
  console.log(`Job ${job.id} completed successfully`);
});

emailWorker.on('failed', (job: Job | undefined, err: Error) => {
  console.error(`Job ${job?.id} failed with error: ${err.message}`);
});

// Graceful shutdown
async function gracefulShutdown(signal: string) {
  console.log(`Received ${signal}, shutting down BullMQ worker...`);
  await emailWorker.close();
  console.log('Worker closed gracefully.');
  process.exit(0);
}

process.on('SIGTERM', () => gracefulShutdown('SIGTERM'));
process.on('SIGINT', () => gracefulShutdown('SIGINT'));
```

### QueueEvents Setup for Progress Tracking

```typescript
// src/queues/email.events.ts
import { QueueEvents } from 'bullmq';
import { redisConnection } from './connection';

export const emailQueueEvents = new QueueEvents('email-queue', {
  connection: redisConnection,
});

emailQueueEvents.on('progress', ({ jobId, data }) => {
  console.log(`Job ${jobId} progress: ${data}%`);
});

emailQueueEvents.on('failed', ({ jobId, failedReason }) => {
  console.warn(`Job ${jobId} reported failure: ${failedReason}`);
});
```

---

## 3. Delayed and Scheduled Jobs

### Delayed Jobs

```typescript
// Enqueue a job to execute 15 minutes in the future
await emailQueue.add(
  'send-reminder',
  {
    userId: 'usr_123',
    templateId: 'abandoned-cart',
    recipientEmail: 'user@example.com',
    variables: { cartUrl: 'https://app.example.com/cart' },
  },
  {
    delay: 15 * 60 * 1000, // 15 minutes in milliseconds
  }
);
```

### Repeatable / Cron Jobs

```typescript
// Run every hour at minute 0
await emailQueue.add(
  'hourly-digest',
  {
    userId: 'system',
    templateId: 'hourly-summary',
    recipientEmail: 'ops@example.com',
    variables: { type: 'system-digest' },
  },
  {
    repeat: {
      pattern: '0 * * * *', // Standard cron syntax
    },
  }
);

// Run every 5 minutes
await emailQueue.add(
  'health-ping',
  { userId: 'system', templateId: 'ping', recipientEmail: '', variables: {} },
  {
    repeat: {
      every: 5 * 60 * 1000,
    },
  }
);
```

---

## 4. Job Flows and Dependencies

BullMQ `FlowProducer` allows building complex parent-child job trees. The parent job will not run until all child jobs have completed successfully.

```typescript
// src/queues/media-flow.ts
import { FlowProducer } from 'bullmq';
import { redisConnection } from './connection';

export const flowProducer = new FlowProducer({ connection: redisConnection });

export async function createMediaProcessingFlow(mediaId: string, sourceUrl: string) {
  const flow = await flowProducer.add({
    name: 'notify-completion',
    queueName: 'notifications-queue',
    data: { mediaId, status: 'ready' },
    children: [
      {
        name: 'generate-thumbnail',
        queueName: 'image-processor',
        data: { mediaId, width: 320, height: 240, sourceUrl },
      },
      {
        name: 'extract-subtitles',
        queueName: 'transcription-processor',
        data: { mediaId, sourceUrl, language: 'en' },
      },
      {
        name: 'transcode-1080p',
        queueName: 'video-transcoder',
        data: { mediaId, resolution: '1080p', sourceUrl },
      },
    ],
  });

  return flow;
}
```

In the parent worker, retrieve the results of child jobs:

```typescript
const notificationWorker = new Worker('notifications-queue', async (job) => {
  // Get results from all child dependencies
  const childrenValues = await job.getChildrenValues();
  console.log('Child task outputs:', childrenValues);
  
  await notifyUser(job.data.mediaId, childrenValues);
}, { connection: redisConnection });
```

---

## 5. Anti-Patterns & Mitigations

### ❌ Anti-Pattern 1: Giant Job Payloads

- **The Mistake**: Serializing raw binary files, full HTML strings, or entire database record sets into the BullMQ job `data` payload.
- **Consequences**:
  - Exceeds Redis memory budgets rapidly.
  - Causes Redis latency spikes and socket timeouts during JSON serialization.
  - Slows down job polling across all workers.
- **The Remedy**: Store the heavy payload in Object Storage (S3, GCS) or Database. Pass only the resource identifier and metadata in the queue payload:
  ```typescript
  // ❌ BAD: Storing 15MB file in Redis
  await queue.add('process-pdf', { buffer: fileBuffer.toString('base64') });

  // ✅ GOOD: Store pointer in Redis, fetch from storage in worker
  await queue.add('process-pdf', { fileKey: 'uploads/2026/usr_42/doc.pdf', mimeType: 'application/pdf' });
  ```

### ❌ Anti-Pattern 2: No Dead Letter Queue (DLQ)

- **The Mistake**: Relying on infinite retries without backoff or failing jobs silently without capturing exhausted failure states.
- **Consequences**:
  - Poison-pill jobs crash workers repeatedly and clog the queue.
  - Failed events are lost permanently without audit trails.
- **The Remedy**: Configure finite attempts with exponential backoff and route unrecoverable failures to a Dead Letter Queue or durable error store:
  ```typescript
  // Worker failed hook handling DLQ routing
  worker.on('failed', async (job, err) => {
    if (job && job.attemptsMade >= (job.opts.attempts || 1)) {
      console.error(`Job ${job.id} exhausted all attempts. Routing to DLQ.`);
      await dlqQueue.add('dead-letter', {
        originalQueue: job.queueName,
        jobId: job.id,
        payload: job.data,
        failedReason: err.message,
        stacktrace: err.stack,
        timestamp: Date.now(),
      });
    }
  });
  ```

### ❌ Anti-Pattern 3: Infinite or Unbounded Concurrency

- **The Mistake**: Setting worker concurrency to excessive numbers (e.g. `concurrency: 500`) or spawning unconstrained parallel promises inside the worker.
- **Consequences**:
  - Exhausts downstream database connection pools.
  - Triggers 429 Too Many Requests from external APIs.
  - Starves the Node.js event loop of CPU and memory, crashing the container.
- **The Remedy**:
  - Tune worker `concurrency` based on job characteristics:
    - CPU-bound tasks: set concurrency to `1` or `2` per core (or use BullMQ Sandboxed Processors).
    - I/O-bound tasks: set concurrency between `5` and `20` depending on database pool limits.
  - Protect rate limits using BullMQ's built-in `limiter`:
    ```typescript
    new Worker('api-sync', async (job) => { /* ... */ }, {
      connection: redisConnection,
      concurrency: 5,
      limiter: { max: 10, duration: 1000 }, // 10 ops/sec
    });
    ```
