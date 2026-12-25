# AGENTS.md: Architectural Rules & Guidelines

All contributors and automated agents working on this repository must strictly adhere to the following architectural rules to maintain scalability, performance, and correctness.

## 1. Database Connection Routing (Primary vs. Replica)
- **Writes (`INSERT`, `UPDATE`, `DELETE`)**: Must **always** be executed against the **PostgreSQL Primary** instance (`DATABASE_PRIMARY_URL`).
- **Reads (`SELECT`)**: Must **always** be routed to the **PostgreSQL Read Replica** instance (`DATABASE_REPLICA_URL`) to offload the primary database, except for immediate read-after-write consistency requirements within the same transaction.

## 2. Caching & Feeds (Redis)
- **Home Feed Caching**: Home timelines must be stored in Redis using Sorted Sets (`ZSET`), where the score is the post creation timestamp.
- **Rate Limiting**: API rate limiting must be enforced using Redis token bucket or sliding window algorithms.

## 3. Event-Driven Architecture (Apache Kafka)
- **Asynchronous Workflows**: Heavy operations (such as fan-out on write, push notifications, and analytics logging) must not block HTTP request cycles. They must be emitted as events to **Apache Kafka** topics (e.g., `post.created`) and processed by background worker consumers.

## 4. Object Storage (MinIO)
- **Binary Media Handling**: Images and large media files must be uploaded directly to **MinIO** (S3-compatible object storage). 
- **Database Boundary**: PostgreSQL must only store text metadata and the resulting public URL/object key pointing to MinIO. Never store image blobs in PostgreSQL.

## 5. Backend Stack (Node.js & TypeScript)
- Backend services must be written in **TypeScript** adhering to strict typing (`strict: true`).
- Maintain clean modular separation between controllers, services, repositories, and workers.
