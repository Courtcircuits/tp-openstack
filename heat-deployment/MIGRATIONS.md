# Database Migrations Guide

This guide explains how to manage database migrations for the heat-deployment project using Alembic.

## Overview

This project uses:
- **Database**: PostgreSQL
- **Migration Tool**: Alembic (SQLAlchemy migration tool)
- **ORM**: SQLAlchemy
- **Configuration**: Database URL from environment variables

## Prerequisites

1. PostgreSQL server running and accessible
2. Database credentials configured in `.env` file
3. Python virtual environment activated
4. Backend dependencies installed (`pip install -r requirements.txt`)

## Configuration

### Database Connection

The database connection is configured via environment variables:

```bash
# .env file
DATABASE_URL=postgresql://user:password@localhost:5432/todo_db
```

Default configuration is in `backend/app/config.py:10-12`.

### Alembic Configuration

Alembic is configured in `backend/alembic.ini` and automatically reads the database URL from your application settings via `backend/alembic/env.py`.

## Common Migration Commands

All commands should be run from the `backend/` directory:

```bash
cd /home/courtcircuits/projects/heat-deployment/backend
```

### 1. Check Current Migration Status

```bash
alembic current
```

Shows the current database revision.

### 2. View Migration History

```bash
alembic history --verbose
```

Lists all migrations with details.

### 3. Create a New Migration

#### Auto-generate (Recommended)

Alembic can automatically detect model changes:

```bash
alembic revision --autogenerate -m "Description of changes"
```

This will:
- Compare your SQLAlchemy models (in `backend/app/models.py`) with the current database schema
- Generate a migration file in `backend/alembic/versions/`
- Create both `upgrade()` and `downgrade()` functions

**Important**: Always review the auto-generated migration file before applying it!

#### Manual Migration

For complex changes, create an empty migration:

```bash
alembic revision -m "Description of changes"
```

Then edit the generated file in `backend/alembic/versions/` to add your migration logic.

### 4. Apply Migrations

#### Upgrade to Latest Version

```bash
alembic upgrade head
```

Applies all pending migrations to bring the database to the latest schema.

#### Upgrade by Steps

```bash
# Upgrade one version forward
alembic upgrade +1

# Upgrade to specific revision
alembic upgrade abc123
```

### 5. Rollback Migrations

#### Downgrade One Version

```bash
alembic downgrade -1
```

#### Downgrade to Specific Version

```bash
alembic downgrade abc123
```

#### Downgrade All (Reset Database)

```bash
alembic downgrade base
```

**Warning**: This will remove all tables managed by migrations!

### 6. Show SQL Without Executing

```bash
# Show SQL for upgrade
alembic upgrade head --sql

# Show SQL for downgrade
alembic downgrade -1 --sql
```

Useful for reviewing changes before applying them.

## Initial Setup (First Time)

If you're setting up the database for the first time:

### Option 1: Create Initial Migration (Recommended)

```bash
cd backend/

# Generate initial migration from current models
alembic revision --autogenerate -m "Initial migration"

# Review the generated migration file
cat alembic/versions/*.py

# Apply the migration
alembic upgrade head
```

### Option 2: Direct Table Creation (Not Recommended)

```python
# In Python shell or script
from app.database import engine, Base
from app.models import Todo

Base.metadata.create_all(bind=engine)
```

**Note**: This bypasses Alembic and won't track migration history. Use Option 1 instead.

## Migration Workflow

### Development Workflow

1. **Make changes to models** in `backend/app/models.py`

2. **Generate migration**:
   ```bash
   alembic revision --autogenerate -m "Add user_id to todos"
   ```

3. **Review the migration** file in `backend/alembic/versions/`:
   - Check that detected changes are correct
   - Add any manual data migrations if needed
   - Test both `upgrade()` and `downgrade()` functions

4. **Test the migration**:
   ```bash
   # Apply migration
   alembic upgrade head

   # Test your application

   # Test rollback (optional)
   alembic downgrade -1
   alembic upgrade head
   ```

5. **Commit migration file** to version control:
   ```bash
   git add backend/alembic/versions/*.py
   git commit -m "Add migration: Add user_id to todos"
   ```

### Production Deployment Workflow

1. **Backup database** before applying migrations:
   ```bash
   pg_dump -U todouser -d todo_db > backup_$(date +%Y%m%d_%H%M%S).sql
   ```

2. **Pull latest code**:
   ```bash
   git pull origin main
   ```

3. **Activate virtual environment**:
   ```bash
   cd /home/courtcircuits/projects/heat-deployment/backend
   source venv/bin/activate
   ```

4. **Install dependencies** (if requirements changed):
   ```bash
   pip install -r requirements.txt
   ```

5. **Check current status**:
   ```bash
   alembic current
   alembic history
   ```

6. **Apply migrations**:
   ```bash
   alembic upgrade head
   ```

7. **Verify migration**:
   ```bash
   alembic current
   # Should show the latest revision
   ```

8. **Restart application**:
   ```bash
   sudo systemctl restart todo-backend
   ```

## Troubleshooting

### Migration Conflicts

If you get merge conflicts in migration files:

```bash
# Check current state
alembic current
alembic history

# Merge heads if multiple branches exist
alembic merge -m "Merge migration branches" head1 head2

# Apply the merge migration
alembic upgrade head
```

### Database Out of Sync

If your database schema doesn't match migration history:

```bash
# Check what Alembic thinks is current
alembic current

# Mark database at specific version without running migrations
alembic stamp head  # or specific revision

# This updates alembic_version table without modifying schema
```

### Migration Failed Partially

If a migration fails midway:

```bash
# Check current version
alembic current

# Fix the migration file or database state manually
# Then either:

# Mark as complete (if you fixed manually)
alembic stamp <revision>

# Or retry the migration
alembic upgrade head
```

### Reset Everything

If you need to completely reset:

```bash
# Downgrade all migrations
alembic downgrade base

# Drop all tables
psql -U todouser -d todo_db -c "DROP SCHEMA public CASCADE; CREATE SCHEMA public;"

# Re-run migrations
alembic upgrade head
```

## Migration File Structure

A typical migration file looks like this:

```python
"""Add user_id to todos

Revision ID: abc123def456
Revises: previous_revision
Create Date: 2025-12-02 10:00:00.000000

"""
from alembic import op
import sqlalchemy as sa

revision = 'abc123def456'
down_revision = 'previous_revision'
branch_labels = None
depends_on = None

def upgrade() -> None:
    # Add column
    op.add_column('todos', sa.Column('user_id', sa.Integer(), nullable=True))

    # Create foreign key
    op.create_foreign_key('fk_todos_user_id', 'todos', 'users', ['user_id'], ['id'])

def downgrade() -> None:
    # Remove foreign key
    op.drop_constraint('fk_todos_user_id', 'todos', type_='foreignkey')

    # Remove column
    op.drop_column('todos', 'user_id')
```

## Best Practices

1. **Always review auto-generated migrations** - They may miss some changes or include unnecessary modifications

2. **Test migrations both ways** - Test both `upgrade` and `downgrade` functions

3. **One logical change per migration** - Keep migrations focused and atomic

4. **Never edit applied migrations** - Create a new migration to fix issues

5. **Use descriptive migration messages** - Makes history easier to understand

6. **Backup before production migrations** - Always have a rollback plan

7. **Test on staging first** - Apply migrations to a staging environment before production

8. **Keep migrations in version control** - Commit migration files with your code changes

9. **Document complex migrations** - Add comments for non-obvious logic or data transformations

10. **Handle data migrations carefully** - When changing schema with existing data, include data transformation logic

## Integration with Deployment

To integrate migrations into your deployment workflow, add this to your deployment script:

```bash
# In deploy-app.sh or similar

echo "Running database migrations..."
cd /home/ubuntu/heat-deployment/backend
source venv/bin/activate
alembic upgrade head

if [ $? -eq 0 ]; then
    echo "Migrations completed successfully"
else
    echo "Migration failed! Rolling back deployment..."
    exit 1
fi

echo "Restarting application..."
sudo systemctl restart todo-backend
```

## Useful Queries

Check Alembic version table directly:

```sql
-- Connect to database
psql -U todouser -d todo_db

-- Check current version
SELECT * FROM alembic_version;

-- View all tables
\dt
```

## References

- Alembic documentation: https://alembic.sqlalchemy.org/
- SQLAlchemy documentation: https://docs.sqlalchemy.org/
- Project configuration: `backend/alembic.ini`
- Migration environment: `backend/alembic/env.py`
- Database models: `backend/app/models.py`
