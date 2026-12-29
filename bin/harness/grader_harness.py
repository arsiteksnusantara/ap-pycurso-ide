#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Python Test Harness terisolasi untuk PyTrainerIDE (Windows 64-bit).
Dijalankan oleh Host Lazarus dengan flag: -I -u -X utf8 -B
"""

from __future__ import annotations

import argparse
import ast
import builtins
import importlib.util
import io
import json
import math
import os
import re
import sys
import time
import tokenize
import traceback
from typing import Any

# Konstanta kontrak protokol & exit code
SCHEMA_VERSION = 1
EXIT_OK = 0
EXIT_HARNESS_ERROR = 2
DEFAULT_MAX_CAPTURE_BYTES = 262144  # 256 KB
MAX_TRACEBACK_CHARS = 16384
MAX_DISPLAY_CHARS = 65536

# Pengamanan referensi asli sistem dalam closure modul sebelum kode pengguna dieksekusi
_HARNESS_FILE = os.path.abspath(__file__)
_ORIG_OPEN = io.open
_ORIG_OS_REPLACE = os.replace
_ORIG_OS_REMOVE = os.remove
_ORIG_JSON_LOAD = json.load
_ORIG_JSON_DUMPS = json.dumps
_ORIG_PERF_COUNTER = time.perf_counter
_ORIG_STDIN = sys.stdin
_ORIG_STDOUT = sys.stdout
_ORIG_STDERR = sys.stderr
_ORIG_ARGV = list(sys.argv)
_ORIG_INPUT = builtins.input
_ORIG_IMPORT = builtins.__import__
_ORIG_FORMAT_EXCEPTION = traceback.format_exception
_ORIG_EXTRACT_TB = traceback.extract_tb
_ORIG_FORMAT_LIST = traceback.format_list

sys.dont_write_bytecode = True

_SPACE_RUN_RE = re.compile(r"[ \t]+")
_SKIP_LOC_TOKENS = frozenset({
    tokenize.COMMENT,
    tokenize.NL,
    tokenize.NEWLINE,
    tokenize.INDENT,
    tokenize.DEDENT,
    tokenize.ENCODING,
    tokenize.ENDMARKER,
})


class _BoundedBytesBuffer:
    """Buffer biner terbatas untuk mencegah error jika kode mengakses sys.stdout.buffer."""

    __slots__ = ("_owner",)

    def __init__(self, owner: "BoundedStringIO") -> None:
        self._owner = owner

    def write(self, data: bytes | bytearray | memoryview) -> int:
        raw = bytes(data)
        self._owner.write(raw.decode("utf-8", errors="replace"))
        return len(raw)

    def flush(self) -> None:
        return None


class BoundedStringIO:
    """Aliran teks stdout/stderr dengan batas keras ukuran byte UTF-8."""

    __slots__ = ("_max_bytes", "_used_bytes", "_chunks", "truncated", "closed", "buffer")

    encoding = "utf-8"
    errors = "replace"
    newlines = None

    def __init__(self, max_bytes: int = DEFAULT_MAX_CAPTURE_BYTES) -> None:
        self._max_bytes = max(1024, int(max_bytes))
        self._used_bytes = 0
        self._chunks: list[str] = []
        self.truncated = False
        self.closed = False
        self.buffer = _BoundedBytesBuffer(self)

    def write(self, text: Any) -> int:
        if self.closed:
            return 0
        s = text if isinstance(text, str) else str(text)
        if not s:
            return 0
        original_len = len(s)
        if self.truncated:
            return original_len

        encoded = s.encode("utf-8", errors="replace")
        remaining = self._max_bytes - self._used_bytes
        if remaining <= 0:
            self.truncated = True
            return original_len

        if len(encoded) <= remaining:
            self._chunks.append(s)
            self._used_bytes += len(encoded)
        else:
            # Potong di batas karakter UTF-8 yang valid
            self._chunks.append(encoded[:remaining].decode("utf-8", errors="ignore"))
            self._used_bytes = self._max_bytes
            self.truncated = True
        return original_len

    def writelines(self, lines: Any) -> None:
        for line in lines:
            self.write(line)

    def getvalue(self) -> str:
        return "".join(self._chunks)

    def flush(self) -> None:
        return None

    def isatty(self) -> bool:
        return False

    def readable(self) -> bool:
        return False

    def writable(self) -> bool:
        return not self.closed

    def seekable(self) -> bool:
        return False

    def close(self) -> None:
        self.closed = True


class _NullStdin:
    """Aliran stdin kosong untuk output_match dan unit_test."""

    encoding = "utf-8"
    errors = "replace"
    closed = False

    def read(self, _size: int = -1) -> str:
        return ""

    def readline(self, _size: int = -1) -> str:
        return ""

    def readlines(self, _hint: int = -1) -> list[str]:
        return []

    def __iter__(self) -> "_NullStdin":
        return self

    def __next__(self) -> str:
        raise StopIteration

    def isatty(self) -> bool:
        return False

    def readable(self) -> bool:
        return True

    def writable(self) -> bool:
        return False

    def seekable(self) -> bool:
        return False

    def close(self) -> None:
        self.closed = True


class _QueueStdin:
    """Aliran stdin terkontrol berbasis antrean baris untuk io_sim."""

    __slots__ = ("_lines", "_idx", "closed")

    encoding = "utf-8"
    errors = "replace"

    def __init__(self, lines: list[str]) -> None:
        self._lines = [str(item).rstrip("\r\n") for item in lines]
        self._idx = 0
        self.closed = False

    def pop_input(self) -> str:
        if self._idx >= len(self._lines):
            raise EOFError(
                "Masukan stdin habis: program memanggil input() lebih banyak dari skenario uji."
            )
        value = self._lines[self._idx]
        self._idx += 1
        return value

    def readline(self, size: int = -1) -> str:
        if self._idx >= len(self._lines):
            return ""
        line = self._lines[self._idx] + "\n"
        self._idx += 1
        if size is not None and size >= 0:
            return line[:size]
        return line

    def read(self, size: int = -1) -> str:
        if self._idx >= len(self._lines):
            return ""
        rest = "\n".join(self._lines[self._idx:]) + "\n"
        self._idx = len(self._lines)
        if size is not None and size >= 0:
            return rest[:size]
        return rest

    def readlines(self, _hint: int = -1) -> list[str]:
        out = [item + "\n" for item in self._lines[self._idx:]]
        self._idx = len(self._lines)
        return out

    def __iter__(self) -> "_QueueStdin":
        return self

    def __next__(self) -> str:
        line = self.readline()
        if not line:
            raise StopIteration
        return line

    def isatty(self) -> bool:
        return False

    def readable(self) -> bool:
        return True

    def writable(self) -> bool:
        return False

    def seekable(self) -> bool:
        return False

    def close(self) -> None:
        self.closed = True


def _restore_runtime() -> None:
    """Pulihkan referensi global Python yang mungkin diubah oleh kode pengguna."""
    sys.stdin = _ORIG_STDIN
    sys.stdout = _ORIG_STDOUT
    sys.stderr = _ORIG_STDERR
    sys.argv = list(_ORIG_ARGV)
    builtins.input = _ORIG_INPUT
    builtins.__import__ = _ORIG_IMPORT


def _atomic_write_json(path: str, payload: dict[str, Any]) -> None:
    """Tulis laporan JSON secara atomik memakai referensi sistem asli."""
    data = _ORIG_JSON_DUMPS(payload, ensure_ascii=False, indent=2)
    tmp_path = f"{path}.tmp"
    try:
        with _ORIG_OPEN(tmp_path, mode="w", encoding="utf-8", newline="\n") as fh:
            fh.write(data)
            fh.flush()
        _ORIG_OS_REPLACE(tmp_path, path)
    except OSError:
        try:
            _ORIG_OS_REMOVE(tmp_path)
        except OSError:
            pass
        with _ORIG_OPEN(path, mode="w", encoding="utf-8", newline="\n") as fh:
            fh.write(data)
            fh.flush()


def _read_text_utf8(path: str) -> str:
    with _ORIG_OPEN(path, mode="r", encoding="utf-8-sig", newline="") as fh:
        return fh.read()


def _elapsed_ms(start_t: float) -> int:
    return max(0, int((_ORIG_PERF_COUNTER() - start_t) * 1000.0))


def _clip_text(value: str | None, limit: int = MAX_DISPLAY_CHARS) -> str | None:
    if value is None:
        return None
    if len(value) <= limit:
        return value
    return value[:limit] + "\n...[dipotong]"


def _format_filtered_traceback(exc: BaseException, source_path: str) -> str:
    """Format traceback dengan menyaring frame internal harness."""
    exc_type = type(exc)
    if isinstance(exc, SyntaxError):
        filename = exc.filename or "user_code.py"
        if os.path.abspath(filename) == os.path.abspath(source_path):
            filename = "user_code.py"
        line_no = exc.lineno or 0
        offset = exc.offset or 0
        text_line = (exc.text or "").rstrip("\r\n")
        pointer = (" " * max(0, offset - 1)) + "^" if offset > 0 else ""
        parts = [f'File "{filename}", line {line_no}']
        if text_line:
            parts.append(f"  {text_line}")
            if pointer:
                parts.append(f"  {pointer}")
        parts.append(f"{exc_type.__name__}: {exc.msg}")
        return "\n".join(parts)[:MAX_TRACEBACK_CHARS]

    tb = exc.__traceback__
    extracted = _ORIG_EXTRACT_TB(tb) if tb is not None else []
    norm_source = os.path.abspath(source_path)
    filtered = []
    for frame in extracted:
        frame_abs = os.path.abspath(frame.filename) if frame.filename else ""
        if frame_abs == _HARNESS_FILE:
            continue
        if frame_abs == norm_source:
            frame = traceback.FrameSummary("user_code.py", frame.lineno, frame.name, line=frame.line)
        filtered.append(frame)

    lines = ["Traceback (most recent call last):"]
    if filtered:
        lines.extend(_ORIG_FORMAT_LIST(filtered))
    err_lines = traceback.format_exception_only(exc_type, exc)
    lines.extend(err_lines)
    return "".join(lines).rstrip("\n")[:MAX_TRACEBACK_CHARS]


def _make_result(
    run_token: str,
    test_case_id: str,
    status: str,
    duration_ms: int,
    *,
    is_hidden: bool = False,
    output_truncated: bool = False,
    expected_display: str | None = None,
    actual_display: str | None = None,
    diff_message: str = "",
    tb_text: str | None = None,
) -> dict[str, Any]:
    """Bangun struktur laporan per test case sekaligus proteksi awal hidden test."""
    if is_hidden:
        expected_out = None
        actual_out = None
        tb_out = None
        if not diff_message:
            diff_message = (
                "Kasus uji tersembunyi lulus."
                if status == "passed"
                else "Kasus uji tersembunyi tidak memenuhi kriteria."
            )
    else:
        expected_out = _clip_text(expected_display)
        actual_out = _clip_text(actual_display)
        tb_out = _clip_text(tb_text, MAX_TRACEBACK_CHARS)

    return {
        "schema_version": SCHEMA_VERSION,
        "run_token": run_token,
        "test_case_id": test_case_id,
        "status": status,
        "duration_ms": int(duration_ms),
        "output_truncated": bool(output_truncated),
        "expected_display": expected_out,
        "actual_display": actual_out,
        "diff_message": diff_message,
        "traceback": tb_out,
    }


def _normalize_text(text: str, opts: dict[str, Any] | None) -> str:
    """Terapkan pipa normalisasi teks untuk output_match dan io_sim."""
    if not opts:
        opts = {}
    out = text
    if opts.get("normalize_newlines", True):
        out = out.replace("\r\n", "\n").replace("\r", "\n")

    trim_trailing = bool(opts.get("trim_trailing_whitespace", True))
    collapse_spaces = bool(opts.get("collapse_spaces", False))
    if trim_trailing or collapse_spaces:
        lines = out.split("\n")
        processed: list[str] = []
        for line in lines:
            if collapse_spaces:
                line = _SPACE_RUN_RE.sub(" ", line)
            if trim_trailing:
                line = line.rstrip()
            processed.append(line)
        out = "\n".join(processed)

    if opts.get("strip_final_newline", True):
        out = out.rstrip("\n")

    if opts.get("ignore_case", False):
        out = out.lower()

    return out


def _compare_output(
    actual_raw: str,
    expected_raw: str,
    match_mode: str,
    norm_opts: dict[str, Any] | None,
) -> tuple[bool, str, str, str]:
    """Bandingkan keluaran aktual vs acuan sesuai match_mode."""
    mode = (match_mode or "exact").lower()
    if mode == "regex":
        norm_nl_actual = actual_raw.replace("\r\n", "\n").replace("\r", "\n")
        norm_nl_expected = expected_raw.replace("\r\n", "\n").replace("\r", "\n")
        flags = re.MULTILINE
        if norm_opts and norm_opts.get("ignore_case", False):
            flags |= re.IGNORECASE
        try:
            matched = re.search(norm_nl_expected, norm_nl_actual, flags) is not None
        except re.error as exc:
            return False, expected_raw, actual_raw, f"Pola regex tidak valid pada konfigurasi uji: {exc}"
        msg = "Keluaran cocok dengan pola regex." if matched else "Keluaran tidak cocok dengan pola regex."
        return matched, expected_raw, actual_raw, msg

    norm_actual = _normalize_text(actual_raw, norm_opts)
    norm_expected = _normalize_text(expected_raw, norm_opts)

    if mode == "exact":
        matched = norm_actual == norm_expected
        msg = "Keluaran cocok persis." if matched else "Keluaran tidak sama dengan hasil yang diharapkan."
    elif mode == "contains":
        matched = norm_expected in norm_actual
        msg = (
            "Keluaran cocok dengan pola yang diharapkan."
            if matched
            else "Keluaran tidak memuat teks yang diharapkan."
        )
    elif mode == "lines":
        actual_lines = norm_actual.split("\n")
        expected_lines = norm_expected.split("\n")
        matched = actual_lines == expected_lines
        if matched:
            msg = "Seluruh baris keluaran cocok."
        elif len(actual_lines) != len(expected_lines):
            msg = f"Jumlah baris berbeda (diharapkan {len(expected_lines)}, aktual {len(actual_lines)})."
        else:
            diff_idx = next(
                (i + 1 for i, (a, b) in enumerate(zip(actual_lines, expected_lines)) if a != b),
                1,
            )
            msg = f"Perbedaan pertama ditemukan pada baris ke-{diff_idx}."
    else:
        return False, expected_raw, actual_raw, f"match_mode tidak dikenali: {match_mode}"

    return matched, norm_expected, norm_actual, msg


def _dotted_name(node: ast.AST) -> str | None:
    """Bangun nama bertitik dari ast.Name / ast.Attribute (misal: os.system)."""
    parts: list[str] = []
    cur = node
    while isinstance(cur, ast.Attribute):
        parts.append(cur.attr)
        cur = cur.value
    if isinstance(cur, ast.Name):
        parts.append(cur.id)
        parts.reverse()
        return ".".join(parts)
    return None


def _count_effective_loc(source: str) -> int:
    """Hitung jumlah baris kode efektif menggunakan tokenize (abaikan komentar/baris kosong)."""
    code_lines: set[int] = set()
    reader = io.StringIO(source).readline
    try:
        for tok in tokenize.generate_tokens(reader):
            if tok.type not in _SKIP_LOC_TOKENS:
                code_lines.add(tok.start[0])
    except (tokenize.TokenError, IndentationError):
        return sum(1 for line in source.splitlines() if line.strip() and not line.lstrip().startswith("#"))
    return len(code_lines)


def _extract_ast_facts(source: str, tree: ast.AST) -> dict[str, Any]:
    """Ekstrak fakta struktural sekali jalan dari AST untuk efisiensi preflight."""
    node_types: set[str] = set()
    calls_full: set[str] = set()
    calls_bare: set[str] = set()
    calls_attr: set[str] = set()
    imports: set[str] = set()
    literals: set[str] = set()
    func_count = 0

    for node in ast.walk(tree):
        node_types.add(type(node).__name__)
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)):
            func_count += 1
        elif isinstance(node, ast.Import):
            for alias in node.names:
                imports.add(alias.name)
                imports.add(alias.name.split(".", 1)[0])
        elif isinstance(node, ast.ImportFrom):
            if node.module:
                imports.add(node.module)
                imports.add(node.module.split(".", 1)[0])
        elif isinstance(node, ast.Call):
            dotted = _dotted_name(node.func)
            if dotted:
                calls_full.add(dotted)
                if "." in dotted:
                    calls_attr.add(dotted.rsplit(".", 1)[1])
                else:
                    calls_bare.add(dotted)
            # Deteksi pemanggilan dinamis __import__('nama_modul')
            if dotted == "__import__" and node.args:
                arg0 = node.args[0]
                if isinstance(arg0, ast.Constant) and isinstance(arg0.value, str):
                    imports.add(arg0.value)
                    imports.add(arg0.value.split(".", 1)[0])
        elif isinstance(node, ast.Constant):
            if node.value is not None:
                literals.add(str(node.value).strip())

    return {
        "node_types": node_types,
        "calls_full": calls_full,
        "calls_bare": calls_bare,
        "calls_attr": calls_attr,
        "imports": imports,
        "literals": literals,
        "func_count": func_count,
        "loc": _count_effective_loc(source),
    }


def _evaluate_ast_check(
    run_token: str,
    tc: dict[str, Any],
    facts: dict[str, Any],
) -> dict[str, Any]:
    """Validasi satu kasus uji ast_check terhadap fakta AST yang sudah diparsing."""
    start_t = _ORIG_PERF_COUNTER()
    tc_id = str(tc.get("test_case_id", ""))
    is_hidden = bool(tc.get("is_hidden", False))
    cfg = tc.get("config") or {}
    issues: list[str] = []

    req_nodes = cfg.get("required_nodes") or []
    for n in req_nodes:
        if n not in facts["node_types"]:
            issues.append(f"Struktur kode wajib tidak ditemukan: {n}")

    forb_nodes = cfg.get("forbidden_nodes") or []
    for n in forb_nodes:
        if n in facts["node_types"]:
            issues.append(f"Struktur kode terlarang terdeteksi: {n}")

    def _has_call(name: str) -> bool:
        if "." in name:
            return name in facts["calls_full"]
        return (name in facts["calls_bare"]) or (name in facts["calls_attr"])

    for name in cfg.get("required_calls") or []:
        if not _has_call(name):
            issues.append(f"Pemanggilan fungsi wajib tidak ditemukan: {name}")

    for name in cfg.get("forbidden_calls") or []:
        if _has_call(name):
            issues.append(f"Pemanggilan fungsi terlarang terdeteksi: {name}")

    for mod in cfg.get("forbidden_imports") or []:
        if mod in facts["imports"]:
            issues.append(f"Import modul terlarang terdeteksi: {mod}")

    min_fn = cfg.get("min_function_count")
    if min_fn is not None and facts["func_count"] < int(min_fn):
        issues.append(f"Jumlah fungsi kurang dari syarat (minimal {min_fn}, aktual {facts['func_count']}).")

    max_loc = cfg.get("max_lines_of_code")
    if max_loc is not None and facts["loc"] > int(max_loc):
        issues.append(f"Jumlah baris kode efektif melebihi batas (maks {max_loc}, aktual {facts['loc']}).")

    for lit in cfg.get("forbid_hardcoded_literals") or []:
        if str(lit).strip() in facts["literals"]:
            issues.append(f"Nilai literal yang dilarang (hardcoded) terdeteksi: {lit}")

    dur = _elapsed_ms(start_t)
    if issues:
        return _make_result(
            run_token,
            tc_id,
            "failed",
            dur,
            is_hidden=is_hidden,
            expected_display="Memenuhi seluruh aturan struktur AST.",
            actual_display="; ".join(issues),
            diff_message="; ".join(issues) if not is_hidden else "Struktur kode belum memenuhi aturan AST.",
        )

    return _make_result(
        run_token,
        tc_id,
        "passed",
        dur,
        is_hidden=is_hidden,
        expected_display="Memenuhi seluruh aturan struktur AST.",
        actual_display="Valid",
        diff_message="Pemeriksaan struktur AST lulus.",
    )


def _run_preflight(task: dict[str, Any]) -> dict[str, Any]:
    """Tahap 0: kompilasi statis (deteksi SyntaxError) + seluruh tes ast_check."""
    start_t = _ORIG_PERF_COUNTER()
    run_token = str(task.get("run_token", ""))
    source_path = str(task.get("source_file_path", ""))
    test_cases = list(task.get("test_cases") or [])
    if not test_cases and isinstance(task.get("test_case"), dict):
        test_cases = [task["test_case"]]

    try:
        source = _read_text_utf8(source_path)
    except OSError as exc:
        return {
            "schema_version": SCHEMA_VERSION,
            "run_token": run_token,
            "mode": "preflight",
            "status": "error",
            "syntax_ok": False,
            "duration_ms": _elapsed_ms(start_t),
            "summary_message": f"Gagal membaca berkas kode pengguna: {exc}",
            "traceback": None,
            "results": [],
        }

    # Uji kompilasi tanpa mengeksekusi kode pengguna
    try:
        compile(source, source_path, "exec")
    except (SyntaxError, IndentationError, TabError) as exc:
        tb_text = _format_filtered_traceback(exc, source_path)
        skipped_results = [
            _make_result(
                run_token,
                str(tc.get("test_case_id", "")),
                "skipped",
                0,
                is_hidden=bool(tc.get("is_hidden", False)),
                diff_message="Dilewati karena terdapat kesalahan sintaks.",
            )
            for tc in test_cases
        ]
        return {
            "schema_version": SCHEMA_VERSION,
            "run_token": run_token,
            "mode": "preflight",
            "status": "syntax_error",
            "syntax_ok": False,
            "duration_ms": _elapsed_ms(start_t),
            "summary_message": f"{type(exc).__name__}: {exc.msg} (baris {exc.lineno})",
            "traceback": tb_text,
            "results": skipped_results,
        }

    ast_cases = [tc for tc in test_cases if tc.get("test_type") == "ast_check"]
    results: list[dict[str, Any]] = []
    if ast_cases:
        tree = ast.parse(source, filename="user_code.py")
        facts = _extract_ast_facts(source, tree)
        for tc in ast_cases:
            results.append(_evaluate_ast_check(run_token, tc, facts))

    all_passed = all(r["status"] == "passed" for r in results)
    return {
        "schema_version": SCHEMA_VERSION,
        "run_token": run_token,
        "mode": "preflight",
        "status": "passed" if all_passed else "failed",
        "syntax_ok": True,
        "duration_ms": _elapsed_ms(start_t),
        "summary_message": (
            "Pemeriksaan sintaks dan AST lulus."
            if all_passed
            else "Sintaks valid, namun terdapat pemeriksaan AST yang gagal."
        ),
        "traceback": None,
        "results": results,
    }


def _run_script_test(
    run_token: str,
    source_path: str,
    tc: dict[str, Any],
    max_capture_bytes: int,
    *,
    use_io_sim: bool,
) -> dict[str, Any]:
    """Jalankan skrip pengguna untuk output_match atau io_sim."""
    start_t = _ORIG_PERF_COUNTER()
    tc_id = str(tc.get("test_case_id", ""))
    is_hidden = bool(tc.get("is_hidden", False))
    cfg = tc.get("config") or {}

    stdout_buf = BoundedStringIO(max_capture_bytes)
    stderr_buf = BoundedStringIO(max_capture_bytes)
    stdin_obj: _NullStdin | _QueueStdin

    if use_io_sim:
        stdin_lines = list(cfg.get("stdin_lines") or [])
        ignore_prompts = bool(cfg.get("ignore_prompts", True))
        stdin_obj = _QueueStdin(stdin_lines)

        def _sim_input(prompt: Any = "") -> str:
            if not ignore_prompts and prompt != "":
                sys.stdout.write(str(prompt))
            return stdin_obj.pop_input()

        input_hook = _sim_input
    else:
        stdin_obj = _NullStdin()

        def _blocked_input(_prompt: Any = "") -> str:
            raise EOFError(
                "Program memanggil input(), tetapi metode uji output_match tidak menyediakan masukan stdin."
            )

        input_hook = _blocked_input

    tb_text: str | None = None
    runtime_error = False
    error_summary = ""

    try:
        source = _read_text_utf8(source_path)
        code_obj = compile(source, source_path, "exec")

        sys.stdin = stdin_obj
        sys.stdout = stdout_buf
        sys.stderr = stderr_buf
        sys.argv = [source_path]
        builtins.input = input_hook

        user_globals: dict[str, Any] = {
            "__name__": "__main__",
            "__file__": source_path,
            "__builtins__": builtins,
        }
        exec(code_obj, user_globals)
    except SystemExit as exc:
        # sys.exit(0) atau quit() dianggap berakhir normal; selain itu error
        if exc.code not in (None, 0):
            runtime_error = True
            if isinstance(exc.code, str):
                stderr_buf.write(exc.code + "\n")
                error_summary = f"Program dihentikan dengan SystemExit: {exc.code}"
            else:
                error_summary = f"Program dihentikan dengan kode keluar non-nol: {exc.code}"
    except BaseException as exc:
        runtime_error = True
        tb_text = _format_filtered_traceback(exc, source_path)
        error_summary = f"{type(exc).__name__}: {exc}"
    finally:
        _restore_runtime()

    dur = _elapsed_ms(start_t)
    truncated = stdout_buf.truncated or stderr_buf.truncated
    actual_raw = stdout_buf.getvalue()

    if runtime_error:
        return _make_result(
            run_token,
            tc_id,
            "error",
            dur,
            is_hidden=is_hidden,
            output_truncated=truncated,
            expected_display=str(cfg.get("expected_output", "")),
            actual_display=actual_raw,
            diff_message=(
                "Terjadi kesalahan runtime pada kasus uji tersembunyi."
                if is_hidden
                else error_summary
            ),
            tb_text=tb_text,
        )

    matched, expected_disp, actual_disp, msg = _compare_output(
        actual_raw,
        str(cfg.get("expected_output", "")),
        str(cfg.get("match_mode", "exact")),
        cfg.get("normalize"),
    )
    if truncated:
        msg = f"{msg} (Catatan: output melebihi batas buffer dan dipotong)."

    return _make_result(
        run_token,
        tc_id,
        "passed" if matched else "failed",
        dur,
        is_hidden=is_hidden,
        output_truncated=truncated,
        expected_display=expected_disp,
        actual_display=actual_disp,
        diff_message=(
            ("Kasus uji tersembunyi lulus." if matched else "Keluaran pada kasus uji tersembunyi tidak sesuai.")
            if is_hidden
            else msg
        ),
    )


def _resolve_target(namespace: dict[str, Any], target_name: str) -> Any:
    """Resolusi nama target (sederhana atau bertitik seperti obj.method)."""
    parts = target_name.split(".")
    if parts[0] not in namespace:
        raise AttributeError(f"Target '{target_name}' tidak ditemukan pada modul pengguna.")
    obj = namespace[parts[0]]
    for part in parts[1:]:
        if not hasattr(obj, part):
            raise AttributeError(f"Atribut '{part}' pada '{target_name}' tidak ditemukan.")
        obj = getattr(obj, part)
    return obj


def _matches_exception_name(exc: BaseException, expected_name: str) -> bool:
    return any(cls.__name__ == expected_name for cls in type(exc).__mro__)


def _check_expected_type(value: Any, expected_type: str | None) -> tuple[bool, str]:
    if not expected_type:
        return True, ""
    actual_type = type(value).__name__
    if actual_type != expected_type:
        return False, f"Tipe data tidak sesuai (diharapkan '{expected_type}', aktual '{actual_type}')."
    return True, ""


def _evaluate_assertion(
    actual: Any,
    assertion: dict[str, Any],
    mod_dict: dict[str, Any],
) -> tuple[bool, str, str]:
    """Evaluasi operator asersi unit_test terhadap nilai aktual."""
    op = str(assertion.get("operator", "equals")).lower()
    expected = assertion.get("expected_value")
    expected_type = assertion.get("expected_type")
    tolerance = float(assertion.get("tolerance", 1e-6))

    type_ok, type_msg = _check_expected_type(actual, expected_type)
    if op == "type_is":
        target_type = str(expected if expected is not None else (expected_type or ""))
        ok = type(actual).__name__ == target_type
        return ok, target_type, (
            "Tipe data sesuai."
            if ok
            else f"Tipe data tidak sesuai (diharapkan '{target_type}', aktual '{type(actual).__name__}')."
        )

    if op == "equals":
        if not type_ok:
            return False, repr(expected), type_msg
        # Hindari anggapan bool == int jika tipe berbeda eksplisit
        ok = (actual == expected) and not (isinstance(actual, bool) ^ isinstance(expected, bool))
        return ok, repr(expected), "Nilai kembalian cocok." if ok else "Nilai kembalian tidak cocok."

    if op == "almost_equal":
        if not type_ok:
            return False, repr(expected), type_msg
        if isinstance(actual, bool) or not isinstance(actual, (int, float)):
            return False, repr(expected), f"Nilai aktual bukan numerik: {type(actual).__name__}."
        try:
            ok = math.isclose(float(actual), float(expected), rel_tol=1e-9, abs_tol=tolerance)
        except (TypeError, ValueError) as exc:
            return False, repr(expected), f"Gagal membandingkan nilai numerik: {exc}"
        return ok, repr(expected), (
            f"Nilai cocok dalam toleransi ±{tolerance}."
            if ok
            else f"Selisih nilai melebihi toleransi ±{tolerance}."
        )

    if op == "in_collection":
        if not type_ok:
            return False, repr(expected), type_msg
        try:
            ok = actual in expected
        except TypeError:
            return False, repr(expected), "expected_value bukan koleksi yang valid."
        return ok, repr(expected), (
            "Nilai ditemukan dalam koleksi acuan."
            if ok
            else "Nilai tidak ditemukan dalam koleksi acuan."
        )

    if op == "custom_expression":
        expr = assertion.get("expression")
        if not expr:
            expr = str(expected or "")
        safe_ns: dict[str, Any] = {
            "__builtins__": {
                "abs": abs,
                "all": all,
                "any": any,
                "bool": bool,
                "dict": dict,
                "float": float,
                "int": int,
                "isinstance": isinstance,
                "len": len,
                "list": list,
                "max": max,
                "min": min,
                "round": round,
                "set": set,
                "sorted": sorted,
                "str": str,
                "sum": sum,
                "tuple": tuple,
                "type": type,
            },
            "math": math,
            "result": actual,
            "actual": actual,
            "expected": expected,
            "module_vars": mod_dict,
        }
        try:
            ok = bool(eval(expr, safe_ns, {}))
        except Exception as exc:
            return False, expr, f"Gagal mengevaluasi custom_expression: {exc}"
        return ok, expr, (
            "Ekspresi asersi bernilai benar."
            if ok
            else "Ekspresi asersi bernilai salah."
        )

    return False, repr(expected), f"Operator asersi tidak dikenali: {op}"


def _run_unit_test(
    run_token: str,
    source_path: str,
    tc: dict[str, Any],
    max_capture_bytes: int,
) -> dict[str, Any]:
    """Muat kode pengguna sebagai modul terisolasi dan uji fungsi/method/variabel."""
    start_t = _ORIG_PERF_COUNTER()
    tc_id = str(tc.get("test_case_id", ""))
    is_hidden = bool(tc.get("is_hidden", False))
    cfg = tc.get("config") or {}

    target_type = str(cfg.get("target_type", "function")).lower()
    target_name = str(cfg.get("target_name", "")).strip()
    setup_code = str(cfg.get("setup_code") or "")
    call_args = list(cfg.get("call_args") or [])
    call_kwargs = dict(cfg.get("call_kwargs") or {})
    assertion = dict(cfg.get("assertion") or {})
    allow_stdout = bool(cfg.get("allow_stdout", True))

    op = str(assertion.get("operator", "equals")).lower()
    expected_exc = assertion.get("expected_exception")
    if op == "raises" and not expected_exc:
        expected_exc = assertion.get("expected_value")

    stdout_buf = BoundedStringIO(max_capture_bytes)
    stderr_buf = BoundedStringIO(max_capture_bytes)
    stdin_obj = _NullStdin()

    def _blocked_input(_prompt: Any = "") -> str:
        raise EOFError("unit_test tidak mengizinkan pemanggilan input() interaktif.")

    try:
        if not target_name:
            raise ValueError("Konfigurasi unit_test tidak memiliki target_name.")

        sys.stdin = stdin_obj
        sys.stdout = stdout_buf
        sys.stderr = stderr_buf
        sys.argv = [source_path]
        builtins.input = _blocked_input

        # Muat sebagai modul bernama non-"__main__" agar blok demo utama dilewati
        spec = importlib.util.spec_from_file_location("_pytrainer_user_mod", source_path)
        if spec is None or spec.loader is None:
            raise RuntimeError("Gagal membuat module spec untuk kode pengguna.")
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)

        exec_ns = mod.__dict__
        if setup_code.strip():
            exec(compile(setup_code, "<setup_code>", "exec"), exec_ns)

        target = _resolve_target(exec_ns, target_name)

        raised_exc: BaseException | None = None
        actual: Any = None
        if target_type == "variable":
            actual = target
        elif target_type in ("function", "class_method"):
            if not callable(target):
                raise TypeError(f"Target '{target_name}' bukan callable ({type(target).__name__}).")
            try:
                actual = target(*call_args, **call_kwargs)
            except BaseException as exc:
                if op == "raises" or expected_exc:
                    raised_exc = exc
                else:
                    raise
        else:
            raise ValueError(f"target_type tidak dikenali: {target_type}")
    except BaseException as exc:
        _restore_runtime()
        dur = _elapsed_ms(start_t)
        tb_text = _format_filtered_traceback(exc, source_path)
        return _make_result(
            run_token,
            tc_id,
            "error",
            dur,
            is_hidden=is_hidden,
            output_truncated=stdout_buf.truncated or stderr_buf.truncated,
            expected_display=repr(expected_exc or assertion.get("expected_value")),
            actual_display=None,
            diff_message=(
                "Terjadi kesalahan runtime pada kasus uji tersembunyi."
                if is_hidden
                else f"{type(exc).__name__}: {exc}"
            ),
            tb_text=tb_text,
        )
    finally:
        _restore_runtime()

    dur = _elapsed_ms(start_t)
    truncated = stdout_buf.truncated or stderr_buf.truncated

    if not allow_stdout and stdout_buf.getvalue():
        return _make_result(
            run_token,
            tc_id,
            "failed",
            dur,
            is_hidden=is_hidden,
            output_truncated=truncated,
            expected_display="(tanpa output stdout)",
            actual_display=stdout_buf.getvalue(),
            diff_message="Fungsi tidak boleh mencetak teks ke stdout pada kasus uji ini.",
        )

    if op == "raises" or expected_exc:
        exc_name = str(expected_exc)
        if raised_exc is None:
            return _make_result(
                run_token,
                tc_id,
                "failed",
                dur,
                is_hidden=is_hidden,
                output_truncated=truncated,
                expected_display=f"Raises {exc_name}",
                actual_display=repr(actual),
                diff_message=(
                    "Kasus uji tersembunyi gagal memicu exception yang diharapkan."
                    if is_hidden
                    else f"Diharapkan memicu exception '{exc_name}', namun tidak ada exception."
                ),
            )
        if _matches_exception_name(raised_exc, exc_name):
            return _make_result(
                run_token,
                tc_id,
                "passed",
                dur,
                is_hidden=is_hidden,
                output_truncated=truncated,
                expected_display=f"Raises {exc_name}",
                actual_display=f"{type(raised_exc).__name__}: {raised_exc}",
                diff_message=(
                    "Kasus uji tersembunyi lulus."
                    if is_hidden
                    else f"Exception '{type(raised_exc).__name__}' terpicu sesuai harapan."
                ),
            )
        return _make_result(
            run_token,
            tc_id,
            "failed",
            dur,
            is_hidden=is_hidden,
            output_truncated=truncated,
            expected_display=f"Raises {exc_name}",
            actual_display=f"{type(raised_exc).__name__}: {raised_exc}",
            diff_message=(
                "Kasus uji tersembunyi memicu exception yang tidak sesuai."
                if is_hidden
                else f"Diharapkan '{exc_name}', aktual '{type(raised_exc).__name__}'."
            ),
        )

    ok, expected_disp, msg = _evaluate_assertion(actual, assertion, exec_ns)
    return _make_result(
        run_token,
        tc_id,
        "passed" if ok else "failed",
        dur,
        is_hidden=is_hidden,
        output_truncated=truncated,
        expected_display=expected_disp,
        actual_display=repr(actual),
        diff_message=(
            ("Kasus uji tersembunyi lulus." if ok else "Nilai kembalian pada kasus uji tersembunyi tidak sesuai.")
            if is_hidden
            else msg
        ),
    )


def _run_single_test(task: dict[str, Any]) -> dict[str, Any]:
    """Dispatcher untuk satu kasus uji dinamis atau ast_check."""
    run_token = str(task.get("run_token", ""))
    source_path = str(task.get("source_file_path", ""))
    max_capture = int(task.get("max_capture_bytes", DEFAULT_MAX_CAPTURE_BYTES))
    tc = task.get("test_case")
    if not isinstance(tc, dict):
        raise ValueError("Paket tugas single_test tidak memuat objek 'test_case'.")

    test_type = str(tc.get("test_type", "")).lower()
    if test_type == "output_match":
        return _run_script_test(run_token, source_path, tc, max_capture, use_io_sim=False)
    if test_type == "io_sim":
        return _run_script_test(run_token, source_path, tc, max_capture, use_io_sim=True)
    if test_type == "unit_test":
        return _run_unit_test(run_token, source_path, tc, max_capture)
    if test_type == "ast_check":
        source = _read_text_utf8(source_path)
        tree = ast.parse(source, filename="user_code.py")
        facts = _extract_ast_facts(source, tree)
        return _evaluate_ast_check(run_token, tc, facts)

    raise ValueError(f"test_type tidak didukung: {test_type}")


def _parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(add_help=False)
    parser.add_argument("--mode", required=True, choices=("preflight", "single_test"))
    parser.add_argument("--task", required=True)
    parser.add_argument("--report", required=True)
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    try:
        args = _parse_args(sys.argv[1:] if argv is None else argv)
    except SystemExit:
        return EXIT_HARNESS_ERROR

    try:
        with _ORIG_OPEN(args.task, mode="r", encoding="utf-8-sig") as fh:
            task = _ORIG_JSON_LOAD(fh)
        if not isinstance(task, dict):
            return EXIT_HARNESS_ERROR
        if int(task.get("schema_version", 0)) != SCHEMA_VERSION:
            return EXIT_HARNESS_ERROR

        mode = str(args.mode)
        if mode == "preflight":
            report = _run_preflight(task)
        else:
            report = _run_single_test(task)

        _atomic_write_json(args.report, report)
        return EXIT_OK
    except Exception:
        return EXIT_HARNESS_ERROR


if __name__ == "__main__":
    raise SystemExit(main())

