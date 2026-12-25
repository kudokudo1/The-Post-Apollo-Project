"""Absolute cue seeking for the already playing/paused exact Optical item."""
from math import isfinite


def position(state):
    if state.get('state') not in ('play', 'pause'):
        return None
    try:
        elapsed, duration = float(state['elapsed']), float(state['duration'])
    except (TypeError, ValueError, KeyError):
        return None
    if not isfinite(elapsed) or not isfinite(duration) or not 0 <= elapsed <= duration or not 0 < duration <= 86400:
        return None
    return {'positionMs': round(elapsed*1000), 'durationMs': round(duration*1000)}


def seek_owned(backend, queue_id, position_ms, matches):
    state=backend.observe()
    prior=position(state)
    if (type(position_ms) is not int or not prior or not 0 <= position_ms < prior['durationMs']
            or not matches(state) or str((state.get('current') or {}).get('queueId')) != queue_id):
        raise ValueError('EXACT PLAYING OR PAUSED OPTICAL CUE REQUIRED')
    # The existing Optical jog uses seekcur. A positive, unsigned value
    # is an absolute position on the very current item, never another
    # queue row. The exact owner/queue witness brackets the command.
    backend.command('seekcur',f'{position_ms/1000:.3f}')
    observed=backend.observe(); actual=position(observed)
    if (not actual or not matches(observed) or observed.get('state')!=state.get('state')
            or abs(actual['positionMs']-position_ms)>750):
        raise ValueError('OPTICAL CUE SEEK NOT CONFIRMED')
    return actual
