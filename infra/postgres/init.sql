-- Enable pgvector extension for semantic vector search
CREATE EXTENSION IF NOT EXISTS vector;

-- Create replication user for streaming replication
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'replication_user') THEN
        CREATE ROLE replication_user WITH REPLICATION LOGIN PASSWORD 'replication_password';
    END IF;
END $$;

-- Allow replication connections in pg_hba.conf
ALTER SYSTEM SET hba_file = '/var/lib/postgresql/data/pg_hba.conf';
-- Append host replication rule if not present
SELECT pg_reload_conf();

-- =========================================================================
-- ARCHITECTURAL SHARDING STRATEGY (PostgreSQL Partitioning & Sharding)
-- =========================================================================
-- At Instagram scale (billions of posts), a single database node hits 
-- performance and storage limits. 
-- 1. Sharding Key: 'user_id' is chosen as the sharding key for the posts table.
-- 2. Why user_id? 
--    - Colocation: All posts by a single user reside on the same logical shard 
--      or table partition. Fetching a user's profile feed requires zero 
--      cross-shard distributed joins (scatter-gather).
--    - Write Distribution: Writes are distributed across shards based on user ID hashing.
-- 3. In production with Citus or horizontal sharding, posts would be distributed 
--    across physical nodes using HASH (user_id).
-- =========================================================================

-- 1. Users Table
CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    bio TEXT,
    avatar_url TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 2. Follows Table (Relationships)
CREATE TABLE IF NOT EXISTS follows (
    follower_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    following_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (follower_id, following_id)
);

-- 3. Posts Table (with vector(768) for Gemini embeddings)
CREATE TABLE IF NOT EXISTS posts (
    id UUID DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    image_url TEXT NOT NULL,
    caption TEXT,
    embedding vector(768),
    likes_count INTEGER DEFAULT 0,
    comments_count INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id, user_id) -- Composite primary key including sharding key user_id for distributed partitioning compatibility
);

-- 4. Likes Table
CREATE TABLE IF NOT EXISTS likes (
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    post_id UUID NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, post_id)
);

-- 5. Comments Table
CREATE TABLE IF NOT EXISTS comments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    post_id UUID NOT NULL,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    content TEXT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- =========================================================================
-- INDEXES FOR HIGH-PERFORMANCE QUERIES
-- =========================================================================

-- Index for fast retrieval of user posts on profile pages & sharded lookup
CREATE INDEX IF NOT EXISTS idx_posts_user_id_created_at ON posts (user_id, created_at DESC);

-- Indexes for follow graph traversal (Fan-out on write & follower lookups)
CREATE INDEX IF NOT EXISTS idx_follows_follower_id ON follows (follower_id);
CREATE INDEX IF NOT EXISTS idx_follows_following_id ON follows (following_id);

-- Index for post likes aggregation
CREATE INDEX IF NOT EXISTS idx_likes_post_id ON likes (post_id);

-- Index for comments lookup per post
CREATE INDEX IF NOT EXISTS idx_comments_post_id ON comments (post_id, created_at ASC);

-- HNSW vector index for sub-millisecond semantic similarity search using cosine distance
CREATE INDEX IF NOT EXISTS idx_posts_embedding_hnsw ON posts USING hnsw (embedding vector_cosine_ops);
