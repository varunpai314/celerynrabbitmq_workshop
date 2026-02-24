"""
tasks.py — Where the magic happens.

@shared_task means this task is registered with whichever Celery app
is configured — keeps tasks decoupled from the app instance itself.

`bind=True` gives the task access to `self`, which lets us call
self.update_state() to push intermediate status updates back to the
broker, so the Flutter app can poll for them.
"""

import time
import random
from celery import shared_task


# ─── Simulated AI pipeline stages ────────────────────────────────────────────
# In a real app, each of these stages would call an actual model or API.
# For the demo we just sleep — but the status messages make it feel real.

PIPELINE_STAGES = [
    ("📄 Reading and parsing document...",       2),
    ("🔍 Extracting text and structure...",       2),
    ("🧠 Running language model analysis...",     4),
    ("📊 Scoring sentiment and key topics...",    3),
    ("✍️  Generating executive summary...",       3),
]

FAKE_SUMMARIES = [
    "Document discusses quarterly revenue trends with a positive outlook. Key theme: growth strategy.",
    "Report outlines supply chain risks in Q3. Recommended action: diversify suppliers.",
    "Technical spec for microservices migration. Main concern: data consistency across services.",
    "Research paper on transformer architectures. Highlights: attention mechanism improvements.",
]


@shared_task(bind=True, max_retries=3)
def analyse_document(self, filename: str, user_id: str):
    """
    Simulates a multi-stage AI document analysis pipeline.

    Django calls this with .delay() — it immediately returns a task_id
    and this function runs asynchronously on a Celery worker.
    """

    total_stages = len(PIPELINE_STAGES)

    for i, (message, duration) in enumerate(PIPELINE_STAGES):
        # Push a status update — Flutter will pick this up on its next poll
        self.update_state(
            state='PROGRESS',
            meta={
                'stage': i + 1,
                'total_stages': total_stages,
                'message': message,
                'percent': int(((i) / total_stages) * 100),
                'filename': filename,
                'user_id': user_id,
            }
        )
        time.sleep(duration)

    # Randomly simulate a failure ~15% of the time (great for live demos!)
    if random.random() < 0.15:
        raise self.retry(
            exc=Exception("Model inference timeout"),
            countdown=5,    # wait 5 seconds before retrying
            max_retries=3
        )

    summary = random.choice(FAKE_SUMMARIES)

    # Return value becomes the task result, stored in the result backend
    return {
        'state': 'SUCCESS',
        'filename': filename,
        'user_id': user_id,
        'summary': summary,
        'word_count': random.randint(800, 5000),
        'sentiment': random.choice(['Positive', 'Neutral', 'Negative']),
        'confidence': f"{random.randint(82, 99)}%",
    }
