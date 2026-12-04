import ast
from pathlib import Path


def test_runtime_source_has_no_network_or_shell_execution_routes() -> None:
    package_root = Path(__file__).parents[2] / "src" / "patch_beyond"
    forbidden_imports = {"socket", "requests", "httpx", "urllib", "subprocess"}
    forbidden_calls = {"eval", "exec", "system", "popen"}
    violations: list[str] = []

    for source_path in package_root.rglob("*.py"):
        tree = ast.parse(source_path.read_text(encoding="utf-8"))
        for node in ast.walk(tree):
            if isinstance(node, ast.Import):
                for alias in node.names:
                    if alias.name.split(".", maxsplit=1)[0] in forbidden_imports:
                        violations.append(f"{source_path}: import {alias.name}")
            elif isinstance(node, ast.ImportFrom) and node.module is not None:
                if node.module.split(".", maxsplit=1)[0] in forbidden_imports:
                    violations.append(f"{source_path}: from {node.module} import ...")
            elif isinstance(node, ast.Call):
                if isinstance(node.func, ast.Name):
                    called_name = node.func.id
                elif isinstance(node.func, ast.Attribute):
                    called_name = node.func.attr
                else:
                    continue
                if called_name in forbidden_calls:
                    violations.append(f"{source_path}: call {called_name}(...) ")

    assert not violations, "Forbidden runtime routes found:\n" + "\n".join(violations)
