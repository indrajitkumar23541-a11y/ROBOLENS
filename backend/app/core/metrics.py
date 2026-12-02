import threading
from collections import defaultdict
from typing import Dict, Tuple


class MetricsRegistry:
    """
    Lightweight thread-safe Prometheus exposition metrics registry.
    Tracks HTTP requests, latency histogram buckets, and domain counters.
    """

    DURATION_BUCKETS = (0.01, 0.05, 0.1, 0.25, 0.5, 1.0, 2.5, 5.0, 10.0)

    def __init__(self):
        self._lock = threading.Lock()
        self._http_requests: Dict[Tuple[str, str, str], int] = defaultdict(int)
        self._http_duration_sum: Dict[Tuple[str, str], float] = defaultdict(float)
        self._http_duration_count: Dict[Tuple[str, str], int] = defaultdict(int)
        self._http_duration_buckets: Dict[Tuple[str, str, str], int] = defaultdict(int)
        self._domain_events: Dict[str, int] = defaultdict(int)

    def observe_request(self, method: str, path: str, status_code: int, duration_seconds: float) -> None:
        status_str = str(status_code)
        with self._lock:
            self._http_requests[(method, path, status_str)] += 1
            self._http_duration_sum[(method, path)] += duration_seconds
            self._http_duration_count[(method, path)] += 1
            for b in self.DURATION_BUCKETS:
                if duration_seconds <= b:
                    self._http_duration_buckets[(method, path, str(b))] += 1
            self._http_duration_buckets[(method, path, "+Inf")] += 1

    def inc_event(self, name: str, count: int = 1) -> None:
        with self._lock:
            self._domain_events[name] += count

    def render_prometheus(self, extra_gauges: Dict[str, float] | None = None) -> str:
        lines = [
            "# HELP robolens_http_requests_total Total HTTP requests processed",
            "# TYPE robolens_http_requests_total counter",
        ]
        with self._lock:
            for (method, path, status_code), val in sorted(self._http_requests.items()):
                lines.append(
                    f'robolens_http_requests_total{{method="{method}",path="{path}",status="{status_code}"}} {val}'
                )

            lines.extend([
                "# HELP robolens_http_request_duration_seconds HTTP request latency histogram",
                "# TYPE robolens_http_request_duration_seconds histogram",
            ])
            for (method, path), count in sorted(self._http_duration_count.items()):
                for b in self.DURATION_BUCKETS:
                    b_val = self._http_duration_buckets.get((method, path, str(b)), 0)
                    lines.append(
                        f'robolens_http_request_duration_seconds_bucket{{method="{method}",path="{path}",le="{b}"}} {b_val}'
                    )
                inf_val = self._http_duration_buckets.get((method, path, "+Inf"), count)
                lines.append(
                    f'robolens_http_request_duration_seconds_bucket{{method="{method}",path="{path}",le="+Inf"}} {inf_val}'
                )
                lines.append(
                    f'robolens_http_request_duration_seconds_sum{{method="{method}",path="{path}"}} '
                    f'{self._http_duration_sum[(method, path)]:.6f}'
                )
                lines.append(
                    f'robolens_http_request_duration_seconds_count{{method="{method}",path="{path}"}} {count}'
                )

            if self._domain_events:
                lines.extend([
                    "# HELP robolens_domain_events_total Domain operational events",
                    "# TYPE robolens_domain_events_total counter",
                ])
                for event_name, val in sorted(self._domain_events.items()):
                    lines.append(f'robolens_domain_events_total{{event="{event_name}"}} {val}')

        if extra_gauges:
            lines.extend([
                "# HELP robolens_runtime_gauge Runtime operational state gauges",
                "# TYPE robolens_runtime_gauge gauge",
            ])
            for gauge_name, val in sorted(extra_gauges.items()):
                lines.append(f'robolens_runtime_gauge{{name="{gauge_name}"}} {val}')

        return "\n".join(lines) + "\n"


metrics_registry = MetricsRegistry()
