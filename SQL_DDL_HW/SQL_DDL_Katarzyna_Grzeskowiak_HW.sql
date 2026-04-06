-- Create database
CREATE DATABASE political_campaign_db;

-- Connect manually, then:
CREATE SCHEMA IF NOT EXISTS campaign;
SET search_path TO campaign;
-- SET search_path defines the default schema for the session.
-- It allows creating and querying tables without specifying schema name explicitly.
-- Without this, objects would be created in the default 'public' schema,
-- which reduces organization and may lead to naming conflicts.

-- COMMENT:
-- Creating a separate schema improves organization and scalability.
-- It allows logical grouping of objects related to political campaigns.

