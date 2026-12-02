"""production hardening: dataset_exports table and composite indexes

Revision ID: 002_production_hardening
Revises: 001_initial_schema
Create Date: 2026-12-01 23:50:00.000000

"""
from typing import Sequence, Union
from alembic import op
import sqlalchemy as sa

revision: str = '002_production_hardening'
down_revision: Union[str, None] = '001_initial_schema'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        'dataset_exports',
        sa.Column('id', sa.String(length=36), nullable=False),
        sa.Column('dataset_id', sa.String(length=36), nullable=False),
        sa.Column('dataset_version_id', sa.String(length=36), nullable=False),
        sa.Column('requested_by', sa.String(length=36), nullable=True),
        sa.Column('format', sa.String(length=50), nullable=False, server_default='LEROBOT'),
        sa.Column('status', sa.String(length=50), nullable=False, server_default='READY'),
        sa.Column('s3_bucket', sa.String(length=100), nullable=False),
        sa.Column('s3_key', sa.String(length=500), nullable=False),
        sa.Column('checksum_sha256', sa.String(length=64), nullable=True),
        sa.Column('file_size_bytes', sa.BigInteger(), nullable=False, server_default='0'),
        sa.Column('total_episodes', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('created_at', sa.DateTime(), nullable=False),
        sa.Column('completed_at', sa.DateTime(), nullable=True),
        sa.ForeignKeyConstraint(['dataset_id'], ['datasets.id'], ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['dataset_version_id'], ['dataset_versions.id'], ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['requested_by'], ['users.id'], ondelete='SET NULL'),
        sa.PrimaryKeyConstraint('id')
    )
    op.create_index('ix_dataset_exports_dataset_id', 'dataset_exports', ['dataset_id'])
    op.create_index('ix_dataset_exports_dataset_version_id', 'dataset_exports', ['dataset_version_id'])
    op.create_index('ix_dataset_exports_requested_by', 'dataset_exports', ['requested_by'])

    op.create_index('ix_submissions_task_status', 'submissions', ['task_id', 'status'])
    op.create_index('ix_audit_logs_resource', 'audit_logs', ['resource_type', 'resource_id'])


def downgrade() -> None:
    op.drop_index('ix_audit_logs_resource', table_name='audit_logs')
    op.drop_index('ix_submissions_task_status', table_name='submissions')
    op.drop_index('ix_dataset_exports_requested_by', table_name='dataset_exports')
    op.drop_index('ix_dataset_exports_dataset_version_id', table_name='dataset_exports')
    op.drop_index('ix_dataset_exports_dataset_id', table_name='dataset_exports')
    op.drop_table('dataset_exports')
