// keeps the Serena gate in front of the model on every request. AGENTS.md
// carries the same rule, but it sits high in a long prompt and the native
// grep/read tools are easy to reach for; this block is appended right before
// dispatch whenever the Serena tools are in the request.
const GATE = `Serena gate (hard rule for code work): before reading or changing source code in a repository, call serena_initial_instructions at the start of the task, then serena_get_symbols_overview or serena_find_symbol for the files and symbols involved. Use serena_find_referencing_symbols for usages, serena_get_diagnostics_for_file after edits, and symbolic edits (serena_replace_symbol_body, serena_insert_after_symbol, serena_rename_symbol, serena_replace_in_files). Source includes .nix, .qml, .lua, .py, .go, .ts, .js, .sh and the like, not only compiled languages. Use grep/rg/glob/read or shell text search only as fallback for non-code configs and templates, generated files, or when Serena finds nothing; never start code exploration with them.`;

export default {
  id: "serena-gate",
  async setup(context) {
    await context.session.hook("context", (event) => {
      const tools = event.tools;
      if (!tools || !Object.keys(tools).some((name) => name.startsWith("serena_"))) return;
      event.system.push({ type: "text", text: GATE });
    });
  },
};
