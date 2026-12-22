# 实现责任人：钟启隽
from . import (
    auth,
    master_data,
    qualifications,
    reservations,
    experiments,
    maintenance,
    incidents,
    resources,
    reports,
)

BLUEPRINTS = (
    auth.bp,
    master_data.bp,
    qualifications.bp,
    reservations.bp,
    experiments.bp,
    maintenance.bp,
    incidents.bp,
    resources.bp,
    reports.bp,
)
