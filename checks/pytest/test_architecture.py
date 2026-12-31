"""Architecture tests for a Python service layout.

Copy into `tests/architecture/test_architecture.py` and adjust ROOT_PACKAGE.
These tests inspect the import graph with the standard library only (no extra
dependency): they fail the build when a forbidden edge appears.

They verify constitution rules:
  3  repository/client only used by services (entry points never import them)
  9  no cycles between service modules
  11 mappers are pure (no repository/client/manager imports)
"""

from __future__ import annotations

import ast
from pathlib import Path

ROOT_PACKAGE = "namespace"
PROJECT_ROOT = Path(__file__).resolve().parents[2]  # adjust to repo layout
PACKAGE_DIR = PROJECT_ROOT / ROOT_PACKAGE

ENTRY_POINTS = {"controller", "command", "task"}
PURE_LAYERS = {"mapper", "factory", "generator", "helper"}
FORBIDDEN_EDGES = {
    # (source layer) -> (forbidden target layers)
    "mapper": {"repository", "client", "manager", "service"},
    "repository": {"client", "service", "controller", "command", "task"},
    "client": {"repository", "service", "entity", "controller", "command", "task"},
    "factory": {"repository", "client", "manager", "service"},
    "generator": {"repository", "client", "manager", "service"},
    "helper": {"repository", "client", "manager", "service"},
    # service -> task is allowed: the service imports the task module to
    # enqueue it (.delay() / .apply_async()), as entrypoints.md requires.
    "service": {"controller", "command"},
}


def _module_name(path: Path) -> str:
    rel = path.relative_to(PROJECT_ROOT).with_suffix("")
    return ".".join(rel.parts)


def _imports(path: Path) -> set[str]:
    tree = ast.parse(path.read_text(encoding="utf-8"))
    found: set[str] = set()
    for node in ast.walk(tree):
        if isinstance(node, ast.Import):
            found.update(alias.name for alias in node.names)
        elif isinstance(node, ast.ImportFrom) and node.module:
            found.add(node.module)
    return found


def _layer(module: str) -> str | None:
    parts = module.split(".")
    if len(parts) >= 2 and parts[0] == ROOT_PACKAGE:
        return parts[1]
    return None


def _all_modules() -> dict[str, Path]:
    return {_module_name(p): p for p in PACKAGE_DIR.rglob("*.py") if p.name != "__init__.py"}


def test_forbidden_layer_edges() -> None:
    violations: list[str] = []
    for module, path in _all_modules().items():
        source_layer = _layer(module)
        if source_layer not in FORBIDDEN_EDGES:
            continue
        for imported in _imports(path):
            target_layer = _layer(imported)
            if target_layer in FORBIDDEN_EDGES[source_layer]:
                violations.append(f"{module} -> {imported}")
    assert not violations, "Forbidden layer imports:\n" + "\n".join(sorted(violations))


def test_entry_points_do_not_import_persistence_or_network() -> None:
    violations: list[str] = []
    for module, path in _all_modules().items():
        if _layer(module) not in ENTRY_POINTS:
            continue
        for imported in _imports(path):
            if _layer(imported) in {"repository", "client", "manager"}:
                violations.append(f"{module} -> {imported}")
    assert not violations, "Entry points importing repository/client/manager:\n" + "\n".join(
        sorted(violations)
    )


def test_no_import_cycles_between_services() -> None:
    graph: dict[str, set[str]] = {}
    for module, path in _all_modules().items():
        if _layer(module) != "service":
            continue
        graph[module] = {imp for imp in _imports(path) if imp.startswith(f"{ROOT_PACKAGE}.service")}

    cycles: list[str] = []
    visiting: list[str] = []
    visited: set[str] = set()

    def dfs(node: str) -> None:
        if node in visiting:
            cycles.append(" -> ".join([*visiting[visiting.index(node):], node]))
            return
        if node in visited:
            return
        visiting.append(node)
        for nxt in graph.get(node, ()):
            dfs(nxt)
        visiting.pop()
        visited.add(node)

    for node in graph:
        dfs(node)
    assert not cycles, "Service import cycles:\n" + "\n".join(cycles)


def test_no_env_reads_outside_container() -> None:
    """os.environ / os.getenv allowed only in container/ (composition root)."""
    violations: list[str] = []
    for module, path in _all_modules().items():
        if _layer(module) == "container":
            continue
        source = path.read_text(encoding="utf-8")
        if "os.environ" in source or "os.getenv" in source:
            violations.append(module)
    assert not violations, "Env reads outside the composition root:\n" + "\n".join(sorted(violations))
