CREATE TABLE workspaces (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    slug TEXT NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT true
);

CREATE TABLE workspace_integrations (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    workspace_id BIGINT NOT NULL REFERENCES workspaces(id),
    integration_type TEXT NOT NULL,
    is_enabled BOOLEAN NOT NULL DEFAULT true
);

CREATE TABLE projects (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    workspace_id BIGINT NOT NULL REFERENCES workspaces(id),
    name TEXT NOT NULL
);

CREATE TABLE project_members (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id BIGINT NOT NULL REFERENCES projects(id),
    user_id BIGINT NOT NULL,
    role TEXT NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT true
);

-- уникальный slug активного пространства
CREATE UNIQUE INDEX idx_active_slug
ON workspaces(slug)
WHERE is_active = true;

BEGIN;

INSERT INTO workspaces (slug, is_active)
VALUES
	('company', true),
	('my-project', true),
	('development', true);

COMMIT;

BEGIN;

INSERT INTO workspaces (slug, is_active)
VALUES
	('company', false);

COMMIT;

BEGIN;

INSERT INTO workspaces (slug, is_active)
VALUES
	('company', true);

ROLLBACK;

-- одна включенная интеграция каждого типа
CREATE UNIQUE INDEX idx_enable_workspace_integration_type
ON workspace_integrations (workspace_id, integration_type)
WHERE is_enabled = TRUE;

INSERT INTO workspace_integrations (workspace_id, integration_type, is_enabled)
VALUES
	(1, 'GITHUB', true),
	(1, 'GITHUB', false),
	(1, 'GITHUB', false),
	(1, 'SLACK', true),
	(1, 'SLACK', false),
	(2, 'GITHUB', true),
	(2, 'JIRA', true),
	(2, 'SLACK', true),
	(2, 'JIRA', false);

INSERT INTO workspace_integrations (workspace_id, integration_type, is_enabled)
VALUES
	(1, 'GITHUB', true);

INSERT INTO workspace_integrations (workspace_id, integration_type, is_enabled)
VALUES
	(2, 'JIRA', true);

-- один активный владелец проекта
CREATE UNIQUE INDEX idx_active_owner
ON project_members (project_id)
WHERE ROLE = 'OWNER'
	AND is_active = TRUE;

INSERT INTO projects (workspace_id, name)
VALUES
    (1, 'Интернет-магазин'),
    (1, 'Мобильное приложение'),
    (1, 'CRM-система'),
    (2, 'Корпоративный сайт'),
    (2, 'Внутренний портал');

INSERT INTO project_members (project_id, user_id, role, is_active)
VALUES
    (1, 100, 'OWNER', true),
    (1, 101, 'DEVELOPER', true),
    (1, 102, 'DEVELOPER', true),
    (1, 103, 'TESTER', true),
    (2, 104, 'OWNER', true),
    (2, 105, 'DEVELOPER', true),
    (2, 106, 'TESTER', true),
    (3, 107, 'OWNER', true),
    (3, 108, 'DEVELOPER', false),
    (4, 109, 'OWNER', true),
    (4, 110, 'DEVELOPER', true),
    (5, 111, 'OWNER', true),
    (5, 112, 'TESTER', true);

INSERT INTO project_members (project_id, user_id, role, is_active)
VALUES
    (1, 201, 'OWNER', false),
    (1, 202, 'OWNER', false);

INSERT INTO project_members (project_id, user_id, role, is_active)
VALUES
    (1, 100, 'OWNER', true);