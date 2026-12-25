# SPEC.md: Scalable Instagram Clone - Technical Specification

## 1. System Overview & Objectives
- **Purpose**: Build an educational Instagram-scale clone over 20 days to master scalable backend architecture, event-driven design, caching strategies, and database replication.
- **Non-Functional Requirements**:
  - p95 home feed load time < 200ms.
  - High availability via NGINX load balancing across 2 backend instances.
  - Asynchronous event processing for feed fan-out and notifications via Kafka.
  - Separation of read and write workloads using PostgreSQL Primary and Read Replica.

## 2. Architecture & Technology Stack
- **Client**: Flutter (Cross-platform mobile app).
- **Edge & Load Balancing**: NGINX (Reverse proxy distributing traffic across 2 Node.js backend instances).
- **Backend API**: Node.js with TypeScript (Express or NestJS).
- **Databases**:
  - **PostgreSQL Primary**: Handles all transactional write operations (Users, Posts, Follows, Likes).
  - **PostgreSQL Read Replica**: Handles read-heavy queries (Feed hydration, user profiles) to offload the primary database.
  - **`pgvector` Extension**: Enables semantic vector search on post captions/descriptions for RAG search.
- **Cache & Rate Limiting**: Redis (Feed caching via sorted sets, rate limiting token bucket).
- **Message Bus**: Apache Kafka (Event streaming for asynchronous fan-out and notifications).
- **Object Storage**: MinIO (S3-compatible object storage for storing raw media binaries).

## 3. Core Architectural Rules (AGENTS.md Compliance)
1. **Database Routing**: All write operations (`INSERT`, `UPDATE`, `DELETE`) must connect to PostgreSQL Primary. All read queries (`SELECT`) must connect to the PostgreSQL Read Replica.
2. **Caching Strategy**: Home feeds must be cached in Redis sorted sets. Cache-aside or write-fanout patterns must be enforced.
3. **Event-Driven Fan-Out**: Post creation events must be published to Kafka. Workers consume these events to distribute post IDs to followers' Redis feeds.
4. **Media Storage**: Binary files (images) must never be stored in PostgreSQL. They must be uploaded directly to MinIO, storing only the secure object URL/key in Postgres.

## 4. Database Schema Design (PostgreSQL)
- **`users` table**: `id` (UUID/PK), `username`, `email`, `password_hash`, `created_at`
- **`follows` table**: `follower_id`, `following_id`, `created_at` (Composite PK)
- **`posts` table**: `id` (UUID/PK), `user_id` (FK), `image_url`, `caption`, `embedding` (vector), `created_at`
- **`likes` table**: `user_id`, `post_id`, `created_at` (Composite PK)

## 5. API Endpoints Contract
- `POST /api/v1/auth/register` - User registration
- `POST /api/v1/auth/login` - User authentication & JWT issuance
- `POST /api/v1/posts` - Upload post (multipart/form-data: image + caption)
- `GET /api/v1/feed` - Retrieve home feed (paginated)
- `POST /api/v1/posts/:id/like` - Like/Unlike a post
- `GET /api/v1/search/semantic?q=...` - Semantic search using `pgvector`

## 6. 20-Day Implementation Roadmap
- **Days 1-3**: Infrastructure Setup (`docker-compose.yml`, Postgres Primary/Replica, Redis, Kafka, MinIO, NGINX).
- **Days 4-7**: Backend Core & Database Setup (TypeScript, TypeORM/Prisma or raw SQL, MinIO integration, Write/Read DB separation).
- **Days 8-11**: Event-Driven Architecture (Kafka producers & consumers, Fan-out-on-write service).
- **Days 12-15**: Caching Layer & Read Replicas (Redis feed caching, replica routing).
- **Days 16-18**: Flutter Mobile Client Integration (Auth, feed UI, post upload flow).
- **Days 19-20**: Advanced Features (`pgvector` RAG search, load balancing verification, polish).
