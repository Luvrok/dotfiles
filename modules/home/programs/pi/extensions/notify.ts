// desktop notifications for prompts that wait on the user (permission asks,
// ask_user_question) and when a run settles. notify-send goes to the
// quickshell notification server, the same as opencode's notify plugin.
import { spawn } from "node:child_process";

function clean(value, limit) {
	return String(value ?? "")
		.replace(/[\u0000-\u001f\u007f]+/g, " ")
		.replace(/\s+/g, " ")
		.trim()
		.slice(0, limit);
}

function notify(title, body, urgency) {
	const t = clean(title, 80) || "Pi";
	const b = clean(body, 300);
	const child = spawn("notify-send", ["-a", "pi", "-u", urgency, "--", t, b], {
		detached: true,
		stdio: "ignore",
	});
	child.on("error", () => {
		// tui fallback when libnotify is not on PATH; rpc stdout stays clean
		if (!process.stdout.isTTY) return;
		try {
			process.stdout.write(`\x1b]777;notify;${t};${b}\x07`);
		} catch {}
	});
	child.unref();
}

export default function notifyExtension(pi) {
	// permission-system emits this when a dialog is about to wait for the user
	pi.events.on("permissions:ui_prompt", (raw) => {
		try {
			const event = raw || {};
			const surface = typeof event.surface === "string" ? event.surface : "tool";
			const requester = event.request && event.request.requester;
			const agent =
				requester && typeof requester.agentName === "string" && requester.agentName
					? ` (${requester.agentName})`
					: "";
			notify("Pi — нужно разрешение", `${surface}${agent}`, "critical");
		} catch {}
	});

	// rpiv-ask-user-question emits the validated questionnaire before showing it
	pi.events.on("rpiv:ask-user:prompt", (raw) => {
		try {
			const event = raw || {};
			const questions = Array.isArray(event.questions) ? event.questions : [];
			const first =
				questions[0] && typeof questions[0].question === "string" ? questions[0].question : "";
			const extra = questions.length > 1 ? ` (+${questions.length - 1})` : "";
			notify("Pi — вопрос", first ? `${first}${extra}` : "Pi ждёт ответа", "critical");
		} catch {}
	});

	// agent_settled means no automatic retry, compaction or queued follow-up is left
	pi.on("agent_settled", (event) => {
		try {
			const aborted = Boolean(event && event.aborted);
			notify("Pi — готово", aborted ? "Остановлено" : "Ждёт ввода", "normal");
		} catch {}
	});
}
