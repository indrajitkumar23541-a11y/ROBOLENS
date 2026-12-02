from fastapi import APIRouter
from app.api.v1.endpoints import auth, tasks, submissions, datasets, health, reviews, audit, reels

api_router = APIRouter()

api_router.include_router(health.router, prefix="/health", tags=["Health"])
api_router.include_router(auth.router, prefix="/auth", tags=["Authentication"])
api_router.include_router(auth.router, prefix="/users", tags=["Users"])
api_router.include_router(reels.router, prefix="/reels", tags=["Reels & Motion Capture"])
api_router.include_router(tasks.router, prefix="/tasks", tags=["Tasks"])
api_router.include_router(submissions.router, prefix="/submissions", tags=["Submissions"])
api_router.include_router(submissions.uploads_router, prefix="/uploads", tags=["Uploads"])
api_router.include_router(reviews.router, prefix="/reviews", tags=["Reviews"])
api_router.include_router(datasets.router, prefix="/datasets", tags=["Datasets"])
api_router.include_router(datasets.exports_router, prefix="/exports", tags=["Exports"])
api_router.include_router(audit.router, prefix="/audit-logs", tags=["Audit"])
