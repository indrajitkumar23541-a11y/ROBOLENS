"""add tiktok reels, social interactions, and robot motion capture tables

Revision ID: 003_tiktok_reels_and_motion
Revises: 002_production_hardening
Create Date: 2026-12-02 14:20:00.000000

"""
from typing import Sequence, Union
from alembic import op
import sqlalchemy as sa

revision: str = '003_tiktok_reels_and_motion'
down_revision: Union[str, None] = '002_production_hardening'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        'user_profiles',
        sa.Column('user_id', sa.String(length=36), nullable=False),
        sa.Column('username', sa.String(length=64), nullable=False),
        sa.Column('bio', sa.String(length=300), nullable=False, server_default=''),
        sa.Column('avatar_url', sa.String(length=500), nullable=True),
        sa.Column('followers_count', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('following_count', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('likes_received_count', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('updated_at', sa.DateTime(), nullable=False),
        sa.ForeignKeyConstraint(['user_id'], ['users.id'], ondelete='CASCADE'),
        sa.PrimaryKeyConstraint('user_id'),
        sa.UniqueConstraint('username')
    )
    op.create_table(
        'reels',
        sa.Column('id', sa.String(length=36), nullable=False),
        sa.Column('creator_id', sa.String(length=36), nullable=False),
        sa.Column('submission_id', sa.String(length=36), nullable=True),
        sa.Column('caption', sa.Text(), nullable=False, server_default=''),
        sa.Column('hashtags', sa.String(length=500), nullable=False, server_default=''),
        sa.Column('music_title', sa.String(length=160), nullable=False),
        sa.Column('motion_category', sa.String(length=100), nullable=False),
        sa.Column('capture_motion_for_robots', sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column('video_path', sa.String(length=500), nullable=True),
        sa.Column('video_url', sa.String(length=500), nullable=False),
        sa.Column('thumbnail_path', sa.String(length=500), nullable=True),
        sa.Column('thumbnail_url', sa.String(length=500), nullable=True),
        sa.Column('duration_ms', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('fps', sa.Float(), nullable=False, server_default='30.0'),
        sa.Column('width', sa.Integer(), nullable=False, server_default='720'),
        sa.Column('height', sa.Integer(), nullable=False, server_default='1280'),
        sa.Column('views_count', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('likes_count', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('comments_count', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('shares_count', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('saves_count', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('motion_status', sa.String(length=20), nullable=False, server_default='PENDING'),
        sa.Column('trajectory_path', sa.String(length=500), nullable=True),
        sa.Column('trajectory_url', sa.String(length=500), nullable=True),
        sa.Column('motion_summary_json', sa.Text(), nullable=True),
        sa.Column('motion_frames_count', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('robot_readiness_score', sa.Float(), nullable=False, server_default='0.0'),
        sa.Column('created_at', sa.DateTime(), nullable=False),
        sa.Column('updated_at', sa.DateTime(), nullable=False),
        sa.ForeignKeyConstraint(['creator_id'], ['users.id'], ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['submission_id'], ['submissions.id'], ondelete='SET NULL'),
        sa.PrimaryKeyConstraint('id')
    )
    op.create_index('ix_reels_creator_created', 'reels', ['creator_id', 'created_at'])
    op.create_index('ix_reels_motion_cat', 'reels', ['motion_category'])

    op.create_table(
        'reel_likes',
        sa.Column('id', sa.String(length=36), nullable=False),
        sa.Column('reel_id', sa.String(length=36), nullable=False),
        sa.Column('user_id', sa.String(length=36), nullable=False),
        sa.Column('created_at', sa.DateTime(), nullable=False),
        sa.ForeignKeyConstraint(['reel_id'], ['reels.id'], ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['user_id'], ['users.id'], ondelete='CASCADE'),
        sa.PrimaryKeyConstraint('id'),
        sa.UniqueConstraint('reel_id', 'user_id', name='uq_reel_like')
    )
    op.create_table(
        'reel_comments',
        sa.Column('id', sa.String(length=36), nullable=False),
        sa.Column('reel_id', sa.String(length=36), nullable=False),
        sa.Column('user_id', sa.String(length=36), nullable=False),
        sa.Column('parent_comment_id', sa.String(length=36), nullable=True),
        sa.Column('body', sa.Text(), nullable=False),
        sa.Column('likes_count', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('created_at', sa.DateTime(), nullable=False),
        sa.ForeignKeyConstraint(['parent_comment_id'], ['reel_comments.id'], ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['reel_id'], ['reels.id'], ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['user_id'], ['users.id'], ondelete='CASCADE'),
        sa.PrimaryKeyConstraint('id')
    )
    op.create_table(
        'reel_saves',
        sa.Column('id', sa.String(length=36), nullable=False),
        sa.Column('reel_id', sa.String(length=36), nullable=False),
        sa.Column('user_id', sa.String(length=36), nullable=False),
        sa.Column('created_at', sa.DateTime(), nullable=False),
        sa.ForeignKeyConstraint(['reel_id'], ['reels.id'], ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['user_id'], ['users.id'], ondelete='CASCADE'),
        sa.PrimaryKeyConstraint('id'),
        sa.UniqueConstraint('reel_id', 'user_id', name='uq_reel_save')
    )
    op.create_table(
        'reel_shares',
        sa.Column('id', sa.String(length=36), nullable=False),
        sa.Column('reel_id', sa.String(length=36), nullable=False),
        sa.Column('user_id', sa.String(length=36), nullable=True),
        sa.Column('channel', sa.String(length=50), nullable=False),
        sa.Column('created_at', sa.DateTime(), nullable=False),
        sa.ForeignKeyConstraint(['reel_id'], ['reels.id'], ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['user_id'], ['users.id'], ondelete='SET NULL'),
        sa.PrimaryKeyConstraint('id')
    )
    op.create_table(
        'user_follows',
        sa.Column('id', sa.String(length=36), nullable=False),
        sa.Column('follower_id', sa.String(length=36), nullable=False),
        sa.Column('following_id', sa.String(length=36), nullable=False),
        sa.Column('created_at', sa.DateTime(), nullable=False),
        sa.ForeignKeyConstraint(['follower_id'], ['users.id'], ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['following_id'], ['users.id'], ondelete='CASCADE'),
        sa.PrimaryKeyConstraint('id'),
        sa.UniqueConstraint('follower_id', 'following_id', name='uq_user_follow')
    )
    op.create_table(
        'notifications',
        sa.Column('id', sa.String(length=36), nullable=False),
        sa.Column('user_id', sa.String(length=36), nullable=False),
        sa.Column('actor_id', sa.String(length=36), nullable=True),
        sa.Column('type', sa.String(length=32), nullable=False),
        sa.Column('reel_id', sa.String(length=36), nullable=True),
        sa.Column('message', sa.String(length=300), nullable=False),
        sa.Column('is_read', sa.Boolean(), nullable=False, server_default=sa.false()),
        sa.Column('created_at', sa.DateTime(), nullable=False),
        sa.ForeignKeyConstraint(['actor_id'], ['users.id'], ondelete='SET NULL'),
        sa.ForeignKeyConstraint(['reel_id'], ['reels.id'], ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['user_id'], ['users.id'], ondelete='CASCADE'),
        sa.PrimaryKeyConstraint('id')
    )


def downgrade() -> None:
    op.drop_table('notifications')
    op.drop_table('user_follows')
    op.drop_table('reel_shares')
    op.drop_table('reel_saves')
    op.drop_table('reel_comments')
    op.drop_table('reel_likes')
    op.drop_index('ix_reels_motion_cat', table_name='reels')
    op.drop_index('ix_reels_creator_created', table_name='reels')
    op.drop_table('reels')
    op.drop_table('user_profiles')
