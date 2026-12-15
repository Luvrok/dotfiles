// keeps Serena first for code without blocking fallback. an LSP can fail,
// return nothing, or not cover a file type, so native read/grep/edit are only
// advised, never refused. the reminder appears in every request and on the
// native tool descriptions; AGENTS.md carries the same rule.
const GATE = `Serena gate (for code work): at the start of a coding task call serena_initial_instructions once, then serena_get_symbols_overview or serena_find_symbol for the source files involved. Use serena_find_referencing_symbols for usages, serena_get_diagnostics_for_file after edits, and symbolic edits (serena_replace_symbol_body, serena_insert_after_symbol, serena_rename_symbol, serena_replace_in_files). Source includes .nix, .qml, .lua, .py, .go, .ts, .js, .sh and the like. If Serena errors, returns nothing useful, or does not cover a file type, fall back to read/grep/rg/glob. Non-code configs, templates and docs can use native tools directly.`;

const TOOL_NOTE = `Serena first for source code (.nix, .qml, .lua, .py, .go, .ts, .js, .sh, etc.): call serena_initial_instructions once, then prefer serena_get_symbols_overview / serena_find_symbol / serena_find_referencing_symbols and symbolic Serena edits. Fall back to this tool if Serena fails, returns nothing useful, or cannot handle the file type. Non-code configs, templates and docs are fine directly.`;

export default {
  id: "serena-gate",
  async setup(context) {
    await context.session.hook("context", (event) => {
      const tools = event.tools;
      if (!tools || !Object.keys(tools).some((name) => name.startsWith("serena_"))) return;
      event.system.push({ type: "text", text: GATE });
    });

    // surface the rule next to the native tools where the choice is made
    if (context.tool?.transform) {
      await context.tool.transform((editor) => {
        for (const id of ["read", "edit", "write", "grep", "glob", "shell"]) {
          if (!editor.get(id)) continue;
          editor.update(id, (tool) => {
            if (typeof tool.description === "string" && !tool.description.startsWith("Serena first for source code"))
              tool.description = `${TOOL_NOTE}\n\n${tool.description}`;
          });
        }
      });
    }
  },
};
