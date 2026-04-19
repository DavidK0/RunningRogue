# This script takes a Lua/Love2D project as input and generates documentation for it.

import os
import re
import sys
import argparse


FUNCTION_DECL_RE = re.compile(r"function\s+([a-zA-Z0-9_.:]+)\s*\((.*?)\)")
FUNCTION_ASSIGN_RE = re.compile(r"([a-zA-Z0-9_.:]+)\s*=\s*function\s*\((.*?)\)")
REQUIRE_RE = re.compile(r"""
    \brequire\s*
    (?:
        \(\s*["']([^"']+)["']\s*\)   # require("module") / require('module')
        |
        ["']([^"']+)["']             # require "module" / require 'module'
    )
""", re.VERBOSE)


def extract_comments_functions_and_requires(file_path):
    with open(file_path, "r", encoding="utf-8") as f:
        lines = f.readlines()

    functions = []
    requires = []
    file_comments = []

    function_depth = 0
    in_multiline_comment = False
    multiline_buffer = []

    pending_comments = []
    collecting_top_comments = True
    seen_any_non_top_content = False

    def flush_multiline_comment_into(buffer_target):
        comment = " ".join(part.strip() for part in multiline_buffer).strip()
        if comment:
            buffer_target.append(comment)

    for line_number, line in enumerate(lines):
        stripped = line.strip()

        # Track require statements anywhere in the file
        for m in REQUIRE_RE.finditer(line):
            module_name = m.group(1) or m.group(2)
            if module_name:
                requires.append(module_name)

        # If inside a function body, ignore comments for documentation association
        if function_depth > 0:
            if re.search(r"\bfunction\b", stripped):
                function_depth += 1
            if re.search(r"\bend\b", stripped):
                function_depth -= 1
            continue

        # Handle multiline comment start
        if stripped.startswith("--[["):
            content_after_start = stripped[4:]

            # Single-line multiline comment: --[[ comment ]]
            if "]]" in content_after_start:
                before_end = content_after_start.split("]]", 1)[0].strip()
                target = file_comments if collecting_top_comments and not seen_any_non_top_content else pending_comments
                if before_end:
                    target.append(before_end)
                continue

            in_multiline_comment = True
            multiline_buffer = [content_after_start.strip()]

            if collecting_top_comments and not seen_any_non_top_content:
                target_buffer = file_comments
            else:
                target_buffer = pending_comments

            current_multiline_target = target_buffer
            continue

        if in_multiline_comment:
            if "]]" in stripped:
                multiline_buffer.append(stripped.split("]]", 1)[0].strip())
                flush_multiline_comment_into(current_multiline_target)
                multiline_buffer = []
                in_multiline_comment = False
            else:
                multiline_buffer.append(stripped)
            continue

        # Single-line comment
        if stripped.startswith("--"):
            comment = stripped[2:].strip()
            if collecting_top_comments and not seen_any_non_top_content:
                if comment:
                    file_comments.append(comment)
            else:
                if comment:
                    pending_comments.append(comment)
            continue

        # Blank line breaks adjacency for function comments.
        # It also ends the "top-of-file comment chain" once we've started it.
        if stripped == "":
            if collecting_top_comments and file_comments:
                collecting_top_comments = False
                seen_any_non_top_content = True
            pending_comments.clear()
            continue

        # Function declaration: function name(...)
        m1 = FUNCTION_DECL_RE.search(line)

        # Function assignment: name = function(...)
        m2 = FUNCTION_ASSIGN_RE.search(line)

        match = m1 or m2

        if match:
            name, args = match.groups()

            functions.append({
                "name": name.strip(),
                "args": args.strip(),
                "comments": pending_comments.copy()
            })

            pending_comments.clear()
            collecting_top_comments = False
            seen_any_non_top_content = True

            function_depth = 1
            continue

        # Any other uncommented code breaks adjacency and ends top-of-file special handling
        pending_comments.clear()
        collecting_top_comments = False
        seen_any_non_top_content = True

    return {
        "file_comments": file_comments,
        "requires": requires,
        "functions": functions,
    }


def generate_documentation(project_path, output_dir):
    lua_files = []

    # Traverse directory and collect Lua files
    for root, _, files in os.walk(project_path):
        for file in files:
            if file.endswith(".lua"):
                lua_files.append(os.path.join(root, file))

    documentation = []

    for file_path in sorted(lua_files):
        rel_path = os.path.relpath(file_path, project_path)
        extracted = extract_comments_functions_and_requires(file_path)

        documentation.append(f"File: {rel_path}")
        documentation.append("-" * (6 + len(rel_path)))

        if extracted["file_comments"]:
            documentation.append("File Comments:")
            for c in extracted["file_comments"]:
                documentation.append(f"  - {c}")
            documentation.append("")

        documentation.append("Requires:")
        if extracted["requires"]:
            for req in extracted["requires"]:
                documentation.append(f"  - {req}")
        else:
            documentation.append("  - None")
        documentation.append("")

        if extracted["functions"]:
            for func in extracted["functions"]:
                documentation.append(f"Function: {func['name']}({func['args']})")

                if func["comments"]:
                    for c in func["comments"]:
                        documentation.append(f"  - {c}")
                else:
                    documentation.append("  - No associated comments")

                documentation.append("")
        else:
            documentation.append("Functions:")
            documentation.append("  - None")
            documentation.append("")

    # Write documentation file
    if not os.path.exists(output_dir):
        os.makedirs(output_dir)

    output_path = os.path.join(output_dir, "DOCUMENTATION.txt")
    with open(output_path, "w", encoding="utf-8") as f:
        f.write("\n".join(documentation))

    print(f"Documentation generated at: {output_path}")

    return output_path


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Generate documentation for a Lua/Love2D project.")
    parser.add_argument("project_path", help="Path to the Lua/Love2D project")
    args = parser.parse_args()

    if not os.path.exists(args.project_path):
        print(f"Error: The path '{args.project_path}' does not exist.")
        sys.exit(1)

    output_dir = os.path.join(args.project_path, "documentation generator")
    output_path = generate_documentation(args.project_path, output_dir)

    print(f"Documentation generated successfully for project at '{os.path.abspath(output_path)}'.")