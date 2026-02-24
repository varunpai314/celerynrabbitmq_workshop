"""
views.py — Two endpoints, that's all we need.

POST /upload/        → dispatches a Celery task, returns task_id immediately
GET  /status/<id>/  → returns the current state of that task

This is the entire async contract: dispatch fast, poll for updates.
"""

import json
from django.http import JsonResponse
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_http_methods
from celery.result import AsyncResult

from api.tasks import analyse_document


@csrf_exempt
@require_http_methods(["POST"])
def upload_document(request):
    """
    Receives a document upload and immediately kicks off a background task.

    The HTTP response returns in milliseconds — Django does NOT wait for
    the analysis to finish. That's the whole point.
    """
    filename = request.FILES.get('document', None)
    user_id  = request.POST.get('user_id', 'anonymous')

    if filename is None:
        return JsonResponse({'error': 'No document provided.'}, status=400)

    filename_str = filename.name

    # .delay() is the Celery magic — this sends the task to RabbitMQ
    # and returns immediately with an AsyncResult (which has a task_id).
    task = analyse_document.delay(filename_str, user_id)

    return JsonResponse({
        'task_id': task.id,
        'message': f'Document "{filename_str}" queued for analysis.',
        'status': 'PENDING',
    }, status=202)  # 202 Accepted — the request is being processed


@require_http_methods(["GET"])
def task_status(request, task_id):
    """
    Polls the result backend for the current state of a task.

    Flutter calls this every 2 seconds until state is SUCCESS or FAILURE.
    """
    result = AsyncResult(task_id)

    state   = result.state
    info    = result.info or {}

    # Celery states: PENDING → STARTED → PROGRESS → SUCCESS / FAILURE
    if state == 'PENDING':
        response = {
            'task_id': task_id,
            'state': 'PENDING',
            'message': 'Waiting in queue...',
            'percent': 0,
        }

    elif state == 'PROGRESS':
        response = {
            'task_id': task_id,
            'state': 'PROGRESS',
            'message': info.get('message', ''),
            'stage':   info.get('stage', 0),
            'total':   info.get('total_stages', 5),
            'percent': info.get('percent', 0),
        }

    elif state == 'SUCCESS':
        response = {
            'task_id':    task_id,
            'state':      'SUCCESS',
            'percent':    100,
            'message':    'Analysis complete!',
            'summary':    info.get('summary', ''),
            'word_count': info.get('word_count', 0),
            'sentiment':  info.get('sentiment', ''),
            'confidence': info.get('confidence', ''),
        }

    elif state == 'FAILURE':
        response = {
            'task_id': task_id,
            'state':   'FAILURE',
            'message': str(info),   # The exception message
            'percent': 0,
        }

    else:
        response = {'task_id': task_id, 'state': state, 'percent': 0}

    return JsonResponse(response)
