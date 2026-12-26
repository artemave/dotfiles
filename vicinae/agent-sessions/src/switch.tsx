import { execFile, spawn } from "node:child_process";
import { homedir } from "node:os";
import { join } from "node:path";
import { createInterface } from "node:readline";
import { promisify } from "node:util";
import {
	Action,
	ActionPanel,
	closeMainWindow,
	Color,
	Icon,
	List,
	PopToRootType,
	showToast,
	Toast,
} from "@vicinae/api";
import { useEffect, useState } from "react";

type Session = {
	id: string;
	agent: "claude" | "codex";
	name: string;
	status: string;
	project: string;
	host: string | null;
	windowId: number;
};

const LIST_SESSIONS = join(homedir(), "bin", "agent-sessions");

function useSessions() {
	const [sessions, setSessions] = useState<Session[]>([]);
	const [isLoading, setIsLoading] = useState(true);

	useEffect(() => {
		const lister = spawn(LIST_SESSIONS);
		let errors = "";

		createInterface({ input: lister.stdout }).on("line", (line) => {
			setSessions((found) => [...found, JSON.parse(line)]);
		});
		lister.stderr.on("data", (chunk) => {
			errors += chunk;
		});
		lister.on("close", (code) => {
			setIsLoading(false);
			if (code) {
				showToast({
					style: Toast.Style.Failure,
					title: "Some agent sessions could not be listed",
					message: errors.trim().split("\n").at(-1),
				});
			}
		});

		return () => {
			lister.kill();
		};
	}, []);

	return { sessions, isLoading };
}

async function focusWindow(session: Session) {
	await promisify(execFile)("swaymsg", [`[con_id=${session.windowId}] focus`]);
	await closeMainWindow({ popToRootType: PopToRootType.Immediate });
}

export default function SwitchSession() {
	const { sessions, isLoading } = useSessions();

	return (
		<List isLoading={isLoading} searchBarPlaceholder="Switch to agent session">
			{sessions.map((session) => (
				<List.Item
					key={session.id}
					id={session.id}
					title={session.name}
					subtitle={session.host ? `${session.project} @ ${session.host}` : session.project}
					keywords={[session.agent, session.project, session.status, ...(session.host ? [session.host] : [])]}
					icon={Icon.SpeechBubble}
					accessories={[
						{ text: session.agent },
						{ tag: { value: session.status, color: session.status === "idle" ? Color.SecondaryText : Color.Green } },
					]}
					actions={
						<ActionPanel>
							<Action title="Switch to session" onAction={() => focusWindow(session)} />
						</ActionPanel>
					}
				/>
			))}
		</List>
	);
}
