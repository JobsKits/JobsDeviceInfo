// Created by Jobs. Deployment metadata only; never reads Cloudflare credentials.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

// >>> Jobs terminal style protection v1 >>>
// 仅监督独立 CLI；导入、预加载和纯文本环境保留原执行方式。
async function jobsTerminalStyleBootstrap(moduleURL) {
  const { fileURLToPath: jobsFileURLToPath } = await import('node:url');
  const jobsFS = await import('node:fs');
  const jobsEntry = process.argv[1];
  if (!jobsEntry) return;
  try {
    if (jobsFS.realpathSync(jobsFileURLToPath(moduleURL)) !== jobsFS.realpathSync(jobsEntry)) return;
  } catch {
    return;
  }
  if (process.env.JOBS_TERMINAL_NODE_REEXEC === jobsEntry) {
    delete process.env.JOBS_TERMINAL_NODE_REEXEC;
    return;
  }
  const jobsPreload = /^(?:-r(?:$|[^-])|--(?:require|import|loader|experimental-loader)(?:=|$))/;
  const jobsNodeOptions = process.env.NODE_OPTIONS || '';
  if (process.execArgv.some(value => jobsPreload.test(value)) ||
      /(?:^|[\s"'])(?:-r(?=$|[^-])|--(?:require|import|loader|experimental-loader)(?=$|[=\s"']))/.test(jobsNodeOptions)) return;
  if (!process.stdin.isTTY || !process.stdout.isTTY || !process.stderr.isTTY ||
      (process.platform !== 'win32' && !process.env.TERM) || process.env.TERM === 'dumb' ||
      Object.prototype.hasOwnProperty.call(process.env, 'NO_COLOR') || process.env.PLAIN_OUTPUT === '1' ||
      process.env.IS_SOURCETREE_RUNTIME === '1' || process.env.TMUX || process.env.STY ||
      Object.keys(process.env).some(key => /^SOURCE_?TREE/i.test(key))) return;

  const { spawn: jobsSpawn } = await import('node:child_process');
  const jobsPath = await import('node:path');
  const jobsOS = await import('node:os');
  const jobsEnvironment = { ...process.env, JOBS_TERMINAL_NODE_REEXEC: jobsEntry };
  const jobsArguments = [...process.execArgv, ...process.argv.slice(1)];
  let jobsTemporary = null;
  let jobsWindowsReceipt = null;
  let jobsCommand;
  let jobsCommandArguments;
  let jobsGuardianStarted = false;
  let jobsInterrupted = false;
  // 临时监督器已执行后，清理失败不能重跑一遍业务。
  const jobsCleanupTemporary = () => {
    if (!jobsTemporary) return;
    try {
      jobsFS.rmSync(jobsTemporary, { recursive: true, force: true });
    } catch (jobsCleanupError) {
      console.error(`[Jobs] 临时监督器清理失败：${jobsCleanupError.message}`);
    }
    jobsTemporary = null;
  };
  try {
    if (process.platform === 'win32') {
      // PowerShell 5 的旧原生参数转义会丢空值；原参数由 Node 桥按数组传递。
      const jobsBridge = [
        "const {spawn}=require('node:child_process');",
        "const signals=require('node:os').constants.signals;",
        "const command=JSON.parse(Buffer.from(process.env.JOBS_TERMINAL_NODE_COMMAND,'base64').toString('utf8'));",
        "require('node:fs').writeFileSync(process.env.JOBS_TERMINAL_NODE_RECEIPT,'started',{flag:'wx',mode:0o600});",
        "delete process.env.JOBS_TERMINAL_NODE_RECEIPT;",
        "delete process.env.JOBS_TERMINAL_NODE_COMMAND;delete process.env.JOBS_TERMINAL_NODE_BRIDGE;",
        "const child=spawn(command.program,command.arguments,{stdio:'inherit',env:process.env});",
        "const interrupt=()=>{};process.on('SIGINT',interrupt);",
        "child.once('error',error=>{console.error('[Jobs] '+error.message);process.exit(1);});",
        "child.once('close',(code,signal)=>{process.removeListener('SIGINT',interrupt);process.exit(code??(signals[signal]?128+signals[signal]:1));});"
      ].join('');
      jobsEnvironment.JOBS_TERMINAL_NODE_COMMAND = Buffer.from(JSON.stringify({
        program: process.execPath, arguments: jobsArguments
      }), 'utf8').toString('base64');
      jobsEnvironment.JOBS_TERMINAL_NODE_BRIDGE = Buffer.from(jobsBridge, 'utf8').toString('base64');
      jobsTemporary = jobsFS.mkdtempSync(jobsPath.join(jobsOS.tmpdir(), 'jobs-terminal-node-'));
      jobsWindowsReceipt = jobsPath.join(jobsTemporary, 'started');
      jobsEnvironment.JOBS_TERMINAL_NODE_RECEIPT = jobsWindowsReceipt;
      const jobsSupervisorPath = jobsPath.join(jobsTemporary, 'supervisor.ps1');
      const jobsWindowsSupervisor = [
        "$__jobsTerminalCommand = @($args)\n",
        "# BEGIN JOBS_TERMINAL_STYLE_V1 - session-only colors; no profile or registry changes.\n",
        "function New-JobsTerminalStyleState {\n",
        "    if ($PSVersionTable.PSVersion.Major -lt 5) { return @{ JobsTerminalPlainFallback = $true; Before = @{} } }\n",
        "    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT -or $Host.Name -ne 'ConsoleHost') { return $null }\n",
        "    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or [Console]::IsErrorRedirected) { return $null }\n",
        "    if ((Test-Path Env:NO_COLOR) -or $env:TERM -ieq 'dumb' -or $env:PLAIN_OUTPUT -eq '1') { return $null }\n",
        "    foreach ($key in [Environment]::GetEnvironmentVariables().Keys) {\n",
        "        if ([string]$key -match '^(?i:SOURCE_?TREE)') { return $null }\n",
        "    }\n",
        "    if (-not ('Jobs.TerminalStyleV1.Native' -as [type])) {\n",
        "        try {\n",
        "        Add-Type -ErrorAction Stop -TypeDefinition @'\n",
        "using System;\n",
        "using System.Collections.Generic;\n",
        "using System.Diagnostics;\n",
        "using System.IO;\n",
        "using System.Runtime.InteropServices;\n",
        "using System.Text;\n",
        "using System.Text.RegularExpressions;\n",
        "namespace Jobs.TerminalStyleV1 {\n",
        "    public static class Native {\n",
        "        [StructLayout(LayoutKind.Explicit, Size=20, CharSet=CharSet.Unicode)]\n",
        "        public struct InputRecord {\n",
        "            [FieldOffset(0)] public ushort Kind;\n",
        "            [FieldOffset(4)] public int Down;\n",
        "            [FieldOffset(8)] public ushort Repeat;\n",
        "            [FieldOffset(10)] public ushort Key;\n",
        "            [FieldOffset(12)] public ushort Scan;\n",
        "            [FieldOffset(14)] public char Character;\n",
        "            [FieldOffset(16)] public uint Modifiers;\n",
        "        }\n",
        "        [DllImport(\"kernel32.dll\")] static extern IntPtr GetStdHandle(int n);\n",
        "        [DllImport(\"kernel32.dll\")] static extern IntPtr GetConsoleWindow();\n",
        "        [DllImport(\"kernel32.dll\")] static extern bool GetConsoleMode(IntPtr h, out uint mode);\n",
        "        [DllImport(\"kernel32.dll\")] static extern bool SetConsoleMode(IntPtr h, uint mode);\n",
        "        [DllImport(\"kernel32.dll\")] static extern uint WaitForSingleObject(IntPtr h, uint milliseconds);\n",
        "        [DllImport(\"kernel32.dll\")] static extern bool GetNumberOfConsoleInputEvents(IntPtr h, out uint count);\n",
        "        [DllImport(\"kernel32.dll\", CharSet=CharSet.Unicode, ExactSpelling=true)] static extern bool ReadConsoleInputW(IntPtr h, [Out] InputRecord[] records, uint count, out uint read);\n",
        "        [DllImport(\"kernel32.dll\", CharSet=CharSet.Unicode, ExactSpelling=true)] static extern bool WriteConsoleInputW(IntPtr h, InputRecord[] records, uint count, out uint written);\n",
        "        const string OwnerName = \"JOBS_TERMINAL_STYLE_WINDOWS_OWNER\";\n",
        "        static readonly string[] Keys = { \"10\", \"11\", \"4;0\", \"4;1\", \"4;2\", \"4;3\", \"4;4\", \"4;5\", \"4;6\", \"4;7\", \"4;8\", \"4;9\", \"4;10\", \"4;11\", \"4;12\", \"4;13\", \"4;14\", \"4;15\" };\n",
        "        static readonly string[] Hex = { \"000000\", \"ff5f56\", \"5fd787\", \"ffd75f\", \"5fafff\", \"d787ff\", \"5fd7ff\", \"eeeeee\", \"9e9e9e\", \"ff8787\", \"87ffaf\", \"ffff87\", \"87bfff\", \"ffafff\", \"afffff\", \"ffffff\" };\n",
        "        static readonly Regex Reply = new Regex(\"\\\\x1b\\\\](?<key>10|11|4;[0-9]{1,2});(?<rgb>rgb:[0-9a-f]{1,4}/[0-9a-f]{1,4}/[0-9a-f]{1,4})(?:\\\\x07|\\\\x1b\\\\\\\\)\", RegexOptions.IgnoreCase);\n",
        "        public sealed class State {\n",
        "            public IntPtr Input, Output;\n",
        "            public uint OutputMode;\n",
        "            public ConsoleColor Foreground, Background;\n",
        "            public Dictionary<string,string> Original, Applied;\n",
        "            public string Owner, PreviousOwner, Recovery;\n",
        "            public bool Active, ModeChanged, Fallback;\n",
        "            public Dictionary<string,string> EnvironmentBefore = new Dictionary<string,string>();\n",
        "        }\n",
        "        static string Escape(string key, string value) { return \"\\x1b]\" + key + \";\" + value + \"\\x07\"; }\n",
        "        static string Rgb(string hex) { return \"rgb:\" + hex.Substring(0,2) + \"/\" + hex.Substring(2,2) + \"/\" + hex.Substring(4,2); }\n",
        "        static string Normal(string rgb) {\n",
        "            string[] parts = rgb.Substring(4).Split('/');\n",
        "            for (int n=0; n<3; n++) {\n",
        "                int maximum = (1 << (4 * parts[n].Length)) - 1;\n",
        "                int value = Convert.ToInt32(parts[n],16);\n",
        "                parts[n] = ((value * 65535L + maximum/2) / maximum).ToString(\"x4\");\n",
        "            }\n",
        "            return String.Join(\"/\",parts);\n",
        "        }\n",
        "        // Preserve unrelated key/window records instead of consuming user input during color queries.\n",
        "        static Dictionary<string,string> Query(State state) {\n",
        "            uint pending;\n",
        "            if (!GetNumberOfConsoleInputEvents(state.Input,out pending) || pending != 0) { return null; }\n",
        "            StringBuilder commands = new StringBuilder();\n",
        "            foreach (string key in Keys) { commands.Append(Escape(key,\"?\")); }\n",
        "            Console.Write(commands.ToString());\n",
        "            List<InputRecord> records = new List<InputRecord>();\n",
        "            List<int> characterIndices = new List<int>();\n",
        "            StringBuilder text = new StringBuilder();\n",
        "            Dictionary<string,string> result = new Dictionary<string,string>();\n",
        "            Stopwatch timer = Stopwatch.StartNew();\n",
        "            try {\n",
        "                while (timer.ElapsedMilliseconds < 600) {\n",
        "                    if (result.Count == Keys.Length && GetNumberOfConsoleInputEvents(state.Input,out pending) && pending == 0) { break; }\n",
        "                    if (WaitForSingleObject(state.Input,20) != 0) { continue; }\n",
        "                    InputRecord[] item = new InputRecord[1]; uint read;\n",
        "                    if (!ReadConsoleInputW(state.Input,item,1,out read) || read != 1) { break; }\n",
        "                    int index = -1;\n",
        "                    if (item[0].Kind == 1 && item[0].Character != '\\0') {\n",
        "                        if (item[0].Down != 0) { index = text.Length; text.Append(item[0].Character); }\n",
        "                        else if (text.Length != 0 && text[text.Length-1] == item[0].Character) { index = text.Length-1; }\n",
        "                    }\n",
        "                    records.Add(item[0]); characterIndices.Add(index);\n",
        "                    foreach (Match match in Reply.Matches(text.ToString())) {\n",
        "                        string key = match.Groups[\"key\"].Value;\n",
        "                        if (Array.IndexOf(Keys,key) >= 0) { result[key] = match.Groups[\"rgb\"].Value; }\n",
        "                    }\n",
        "                }\n",
        "            } finally {\n",
        "                bool[] used = new bool[text.Length];\n",
        "                foreach (Match match in Reply.Matches(text.ToString())) {\n",
        "                    for (int n=match.Index; n<match.Index+match.Length; n++) { used[n] = true; }\n",
        "                }\n",
        "                List<InputRecord> replay = new List<InputRecord>();\n",
        "                for (int n=0; n<records.Count; n++) {\n",
        "                    int index = characterIndices[n];\n",
        "                    if (index < 0 || !used[index]) { replay.Add(records[n]); }\n",
        "                }\n",
        "                if (replay.Count != 0) {\n",
        "                    uint written;\n",
        "                    if (!WriteConsoleInputW(state.Input,replay.ToArray(),(uint)replay.Count,out written) || written != replay.Count) {\n",
        "                        Console.Error.WriteLine(\"[Jobs] Could not replay terminal input; color protection is unavailable.\");\n",
        "                        result.Clear();\n",
        "                    }\n",
        "                }\n",
        "            }\n",
        "            return result.Count == Keys.Length ? result : null;\n",
        "        }\n",
        "        static void Plain(State state) {\n",
        "            foreach (string key in new string[] { \"NO_COLOR\", \"PLAIN_OUTPUT\", \"FORCE_COLOR\", \"CLICOLOR\", \"ANSI_COLORS_DISABLED\" }) {\n",
        "                state.EnvironmentBefore[key] = Environment.GetEnvironmentVariable(key);\n",
        "                Environment.SetEnvironmentVariable(key, key == \"FORCE_COLOR\" || key == \"CLICOLOR\" ? \"0\" : \"1\");\n",
        "            }\n",
        "            state.Fallback = true;\n",
        "        }\n",
        "        public static void Enter(State state) {\n",
        "            try {\n",
        "                state.Input = GetStdHandle(-10); state.Output = GetStdHandle(-11);\n",
        "                uint inputMode;\n",
        "                if (!GetConsoleMode(state.Input,out inputMode) || !GetConsoleMode(state.Output,out state.OutputMode)) { Plain(state); return; }\n",
        "                IntPtr window = GetConsoleWindow();\n",
        "                if (window == IntPtr.Zero) { Plain(state); return; }\n",
        "                string identity = window.ToInt64().ToString(\"x\");\n",
        "                state.PreviousOwner = Environment.GetEnvironmentVariable(OwnerName);\n",
        "                if (!String.IsNullOrEmpty(state.PreviousOwner)) {\n",
        "                    string[] owner = state.PreviousOwner.Split(':');\n",
        "                    int pid; long started;\n",
        "                    if (owner.Length == 3 && owner[0] == identity && Int32.TryParse(owner[1],out pid) && Int64.TryParse(owner[2],out started)) {\n",
        "                        try { if (Process.GetProcessById(pid).StartTime.ToUniversalTime().Ticks == started) { return; } } catch {}\n",
        "                    }\n",
        "                }\n",
        "                state.Foreground = Console.ForegroundColor; state.Background = Console.BackgroundColor;\n",
        "                if ((state.OutputMode & 4) == 0) {\n",
        "                    if (!SetConsoleMode(state.Output,state.OutputMode | 4)) { Plain(state); return; }\n",
        "                    state.ModeChanged = true;\n",
        "                }\n",
        "                state.Original = Query(state);\n",
        "                if (state.Original == null) { Restore(state); Plain(state); return; }\n",
        "                state.Applied = new Dictionary<string,string>();\n",
        "                state.Applied[\"10\"] = \"rgb:ff/ff/ff\"; state.Applied[\"11\"] = \"rgb:00/00/00\";\n",
        "                for (int n=0; n<16; n++) { state.Applied[\"4;\"+n] = Rgb(Hex[n]); }\n",
        "                StringBuilder restore = new StringBuilder();\n",
        "                foreach (string key in Keys) { restore.Append(Escape(key,state.Original[key])); }\n",
        "                string encoded = Convert.ToBase64String(Encoding.UTF8.GetBytes(restore.ToString()));\n",
        "                state.Recovery = Path.Combine(Path.GetTempPath(),\"JobsTerminalStyle-\"+Process.GetCurrentProcess().Id+\"-\"+Guid.NewGuid().ToString(\"N\")+\".ps1\");\n",
        "                string manual = \"# Restore only the session colors saved by this Jobs script.\\r\\n\"+\n",
        "                    \"if ([Console]::IsOutputRedirected) { throw 'Run in the original console.' }\\r\\n\"+\n",
        "                    \"Add-Type -Namespace Jobs -Name RecoveryConsole -MemberDefinition '[System.Runtime.InteropServices.DllImport(\\\"kernel32.dll\\\")] public static extern System.IntPtr GetStdHandle(int n); [System.Runtime.InteropServices.DllImport(\\\"kernel32.dll\\\")] public static extern bool GetConsoleMode(System.IntPtr h, out uint m); [System.Runtime.InteropServices.DllImport(\\\"kernel32.dll\\\")] public static extern bool SetConsoleMode(System.IntPtr h, uint m);'\\r\\n\"+\n",
        "                    \"$h = [Jobs.RecoveryConsole]::GetStdHandle(-11); [uint32]$m = 0\\r\\n\"+\n",
        "                    \"if (-not [Jobs.RecoveryConsole]::GetConsoleMode($h, [ref]$m)) { throw 'Run in the original console.' }\\r\\n\"+\n",
        "                    \"try {\\r\\nif (-not [Jobs.RecoveryConsole]::SetConsoleMode($h, ($m -bor 4))) { throw 'Cannot enable terminal recovery.' }\\r\\n\"+\n",
        "                    \"[Console]::Write([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('\"+encoded+\"')))\\r\\n\"+\n",
        "                    \"[Console]::ForegroundColor = [ConsoleColor]\"+((int)state.Foreground)+\"\\r\\n\"+\n",
        "                    \"[Console]::BackgroundColor = [ConsoleColor]\"+((int)state.Background)+\"\\r\\n\"+\n",
        "                    \"[Console]::Write([string][char]27 + '[39;49m')\\r\\n\"+\n",
        "                    \"} finally { [void][Jobs.RecoveryConsole]::SetConsoleMode($h, $m) }\\r\\n\";\n",
        "                File.WriteAllText(state.Recovery,manual,new UTF8Encoding(false));\n",
        "                state.Owner = identity+\":\"+Process.GetCurrentProcess().Id+\":\"+Process.GetCurrentProcess().StartTime.ToUniversalTime().Ticks;\n",
        "                Environment.SetEnvironmentVariable(OwnerName,state.Owner);\n",
        "                state.Active = true;\n",
        "                foreach (string key in Keys) { Console.Write(Escape(key,state.Applied[key])); }\n",
        "                Console.ForegroundColor = ConsoleColor.White; Console.BackgroundColor = ConsoleColor.Black;\n",
        "                Dictionary<string,string> check = Query(state);\n",
        "                foreach (string key in Keys) {\n",
        "                    if (check == null || Normal(check[key]) != Normal(state.Applied[key])) { Restore(state); Plain(state); return; }\n",
        "                }\n",
        "            } catch (Exception error) {\n",
        "                Restore(state); Plain(state);\n",
        "                Console.Error.WriteLine(\"[Jobs] Terminal style unavailable: \" + error.Message);\n",
        "            }\n",
        "        }\n",
        "        public static void Restore(State state) {\n",
        "            if (state == null) { return; }\n",
        "            try {\n",
        "                if (state.Active) {\n",
        "                    Dictionary<string,string> current = Query(state);\n",
        "                    bool complete = current != null;\n",
        "                    if (current != null) {\n",
        "                        bool restoreForeground = Console.ForegroundColor == ConsoleColor.White && Normal(current[\"10\"]) == Normal(state.Applied[\"10\"]) && Normal(current[\"4;15\"]) == Normal(state.Applied[\"4;15\"]);\n",
        "                        bool restoreBackground = Console.BackgroundColor == ConsoleColor.Black && Normal(current[\"11\"]) == Normal(state.Applied[\"11\"]) && Normal(current[\"4;0\"]) == Normal(state.Applied[\"4;0\"]);\n",
        "                        foreach (string key in Keys) {\n",
        "                            if (Normal(current[key]) == Normal(state.Applied[key])) { Console.Write(Escape(key,state.Original[key])); }\n",
        "                            else if (Normal(current[key]) != Normal(state.Original[key])) {\n",
        "                                complete = false; Console.Error.WriteLine(\"[Jobs] Kept a concurrent color change: \" + key);\n",
        "                            }\n",
        "                        }\n",
        "                        if (restoreForeground) { Console.ForegroundColor = state.Foreground; Console.Write(\"\\x1b[39m\"); }\n",
        "                        if (restoreBackground) { Console.BackgroundColor = state.Background; Console.Write(\"\\x1b[49m\"); }\n",
        "                    }\n",
        "                    if (complete) {\n",
        "                        Dictionary<string,string> check = Query(state);\n",
        "                        foreach (string key in Keys) { if (check == null || Normal(check[key]) != Normal(state.Original[key])) { complete = false; } }\n",
        "                    }\n",
        "                    if (complete) { File.Delete(state.Recovery); }\n",
        "                    else { Console.Error.WriteLine(\"[Jobs] Color restore needs review. Manual recovery: powershell -NoProfile -File \\\"\"+state.Recovery+\"\\\"\"); }\n",
        "                }\n",
        "            } catch (Exception error) {\n",
        "                Console.Error.WriteLine(\"[Jobs] Color restore failed: \"+error.Message+\"; recovery: \"+state.Recovery);\n",
        "            } finally {\n",
        "                if (state.Owner != null && Environment.GetEnvironmentVariable(OwnerName) == state.Owner) { Environment.SetEnvironmentVariable(OwnerName,state.PreviousOwner); }\n",
        "                state.Active = false;\n",
        "                uint currentMode;\n",
        "                if (state.ModeChanged && GetConsoleMode(state.Output,out currentMode) && currentMode == (state.OutputMode | 4)) { SetConsoleMode(state.Output,state.OutputMode); }\n",
        "                state.ModeChanged = false;\n",
        "                if (state.Fallback) {\n",
        "                    foreach (KeyValuePair<string,string> pair in state.EnvironmentBefore) {\n",
        "                        string applied = pair.Key == \"FORCE_COLOR\" || pair.Key == \"CLICOLOR\" ? \"0\" : \"1\";\n",
        "                        if (Environment.GetEnvironmentVariable(pair.Key) == applied) { Environment.SetEnvironmentVariable(pair.Key,pair.Value); }\n",
        "                    }\n",
        "                    state.Fallback = false;\n",
        "                }\n",
        "            }\n",
        "        }\n",
        "    }\n",
        "}\n",
        "'@\n",
        "        } catch {\n",
        "            [Console]::Error.WriteLine('[Jobs] Terminal style setup failed; using plain output: ' + $_.Exception.Message)\n",
        "            return @{ JobsTerminalPlainFallback = $true; Before = @{} }\n",
        "        }\n",
        "    }\n",
        "    return New-Object Jobs.TerminalStyleV1.Native+State\n",
        "}\n",
        "# Guard setup is optional; failure keeps business behavior and the user's original terminal settings.\n",
        "function Start-JobsTerminalStyle {\n",
        "    param($State)\n",
        "    if ($State -is [Collections.IDictionary] -and $State.Contains('JobsTerminalPlainFallback')) {\n",
        "        foreach ($key in @('NO_COLOR', 'PLAIN_OUTPUT', 'FORCE_COLOR', 'CLICOLOR', 'ANSI_COLORS_DISABLED')) {\n",
        "            $State.Before[$key] = [Environment]::GetEnvironmentVariable($key)\n",
        "            [Environment]::SetEnvironmentVariable($key, $(if (@('FORCE_COLOR', 'CLICOLOR') -contains $key) { '0' } else { '1' }))\n",
        "        }\n",
        "        return\n",
        "    }\n",
        "    if ($null -ne $State) { [Jobs.TerminalStyleV1.Native]::Enter($State) }\n",
        "}\n",
        "# A finally block also runs for script exit and Ctrl+C; direct .NET calls avoid stopped pipelines.\n",
        "function Stop-JobsTerminalStyle {\n",
        "    param($State)\n",
        "    if ($State -is [Collections.IDictionary] -and $State.Contains('JobsTerminalPlainFallback')) {\n",
        "        foreach ($key in $State.Before.Keys) {\n",
        "            $applied = if (@('FORCE_COLOR', 'CLICOLOR') -contains $key) { '0' } else { '1' }\n",
        "            if ([Environment]::GetEnvironmentVariable($key) -ceq $applied) { [Environment]::SetEnvironmentVariable($key, $State.Before[$key]) }\n",
        "        }\n",
        "        return\n",
        "    }\n",
        "    if ($null -ne $State) { [Jobs.TerminalStyleV1.Native]::Restore($State) }\n",
        "}\n",
        "# END JOBS_TERMINAL_STYLE_V1\n",
        "\n",
        "$__jobsTerminalStyleState = $null\n",
        "$__jobsTerminalExitCode = 0\n",
        "try {\n",
        "    $__jobsTerminalStyleState = New-JobsTerminalStyleState\n",
        "    Start-JobsTerminalStyle $__jobsTerminalStyleState\n",
        "    if ($null -eq $__jobsTerminalCommand -or $__jobsTerminalCommand.Count -eq 0) { throw 'A program is required.' }\n",
        "    $__jobsTerminalProgram = $__jobsTerminalCommand[0]\n",
        "    $__jobsTerminalArguments = @()\n",
        "    if ($__jobsTerminalCommand.Count -gt 1) { $__jobsTerminalArguments = @($__jobsTerminalCommand[1..($__jobsTerminalCommand.Count-1)]) }\n",
        "    $LASTEXITCODE = 0\n",
        "    & $__jobsTerminalProgram @__jobsTerminalArguments\n",
        "    $__jobsTerminalCommandSucceeded = $?\n",
        "    $__jobsTerminalExitCode = $LASTEXITCODE\n",
        "    if (-not $__jobsTerminalCommandSucceeded -and $__jobsTerminalExitCode -eq 0) { $__jobsTerminalExitCode = 1 }\n",
        "} finally {\n",
        "    Stop-JobsTerminalStyle $__jobsTerminalStyleState\n",
        "}\n",
        "exit $__jobsTerminalExitCode\n",
      ].join('');
      jobsFS.writeFileSync(jobsSupervisorPath, jobsWindowsSupervisor, { mode: 0o600, flag: 'wx' });
      jobsCommand = process.env.SystemRoot
        ? jobsPath.join(process.env.SystemRoot, 'System32', 'WindowsPowerShell', 'v1.0', 'powershell.exe')
        : 'powershell.exe';
      jobsCommandArguments = ['-NoProfile', '-File', jobsSupervisorPath, process.execPath, '-e',
        "eval(Buffer.from(process.env.JOBS_TERMINAL_NODE_BRIDGE,'base64').toString())"];
    } else {
      const jobsPOSIXSupervisor = [
        "# 临时保护当前终端配色，业务进程自行管理原有退出清理。\n",
        "jobs_terminal_style_run() {\n",
        "    # 无法可靠保存原色时，沿用脚本已有的纯文本约定。\n",
        "    jobs_terminal_style_plain() {\n",
        "        PLAIN_OUTPUT=1\n",
        "        NO_COLOR=1\n",
        "        FORCE_COLOR=0\n",
        "        CLICOLOR=0\n",
        "        ANSI_COLORS_DISABLED=1\n",
        "        npm_config_color=false\n",
        "        export PLAIN_OUTPUT NO_COLOR FORCE_COLOR CLICOLOR ANSI_COLORS_DISABLED npm_config_color\n",
        "        if \"$@\"; then\n",
        "            jobs_style_exit_status=0\n",
        "        else\n",
        "            jobs_style_exit_status=$?\n",
        "        fi\n",
        "        exit \"$jobs_style_exit_status\"\n",
        "    }\n",
        "    if [ ! -t 0 ] || [ ! -t 1 ] || [ -z \"${TERM:-}\" ] ||\n",
        "       [ \"${TERM:-}\" = dumb ] || [ \"${NO_COLOR+x}\" = x ] ||\n",
        "       [ \"${PLAIN_OUTPUT:-0}\" = 1 ] || [ \"${IS_SOURCETREE_RUNTIME:-0}\" = 1 ] ||\n",
        "       env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then\n",
        "        if \"$@\"; then\n",
        "            jobs_style_exit_status=0\n",
        "        else\n",
        "            jobs_style_exit_status=$?\n",
        "        fi\n",
        "        exit \"$jobs_style_exit_status\"\n",
        "    fi\n",
        "    if [ -n \"${TMUX:-}${STY:-}\" ]; then\n",
        "        jobs_terminal_style_plain \"$@\"\n",
        "    fi\n",
        "    jobs_style_tty=$(tty 2>/dev/null) || jobs_terminal_style_plain \"$@\"\n",
        "    if ! ps -o pgid= -o tpgid= -p \"$$\" 2>/dev/null |\n",
        "         LC_ALL=C awk 'NF == 2 && $1 == $2 && $1 > 0 { foreground = 1 } END { exit !foreground }'; then\n",
        "        jobs_terminal_style_plain \"$@\"\n",
        "    fi\n",
        "    case ${JOBS_TERMINAL_STYLE_OWNER:-} in\n",
        "        ''|*[!0-9]*) ;;\n",
        "        *)\n",
        "            if [ \"${JOBS_TERMINAL_STYLE_TTY:-}\" = \"$jobs_style_tty\" ] &&\n",
        "               kill -0 \"$JOBS_TERMINAL_STYLE_OWNER\" 2>/dev/null; then\n",
        "                if \"$@\"; then\n",
        "                    jobs_style_exit_status=0\n",
        "                else\n",
        "                    jobs_style_exit_status=$?\n",
        "                fi\n",
        "                exit \"$jobs_style_exit_status\"\n",
        "            fi\n",
        "            ;;\n",
        "    esac\n",
        "    jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_terminal_style_plain \"$@\"\n",
        "    jobs_style_saved=''\n",
        "    jobs_style_saved_rows=''\n",
        "    jobs_style_applied_rows=''\n",
        "    jobs_style_changed=0\n",
        "    jobs_style_applied_complete=0\n",
        "    jobs_style_query_active=0\n",
        "    jobs_style_recovery=''\n",
        "    jobs_style_exit_status=0\n",
        "    jobs_style_esc=$(printf '\\033')\n",
        "    jobs_style_bel=$(printf '\\007')\n",
        "    # 只接受本次请求对应的 RGB 响应；非协议输入使本次探测失败。\n",
        "    jobs_terminal_style_query() {\n",
        "        jobs_style_query_key=$1\n",
        "        printf '\\033]%s;?\\007' \"$jobs_style_query_key\" > /dev/tty || return 1\n",
        "        jobs_style_reply=''\n",
        "        for jobs_style_attempt in 1 2 3; do\n",
        "            jobs_style_piece=$(dd bs=256 count=1 2>/dev/null < /dev/tty)\n",
        "            jobs_style_reply=$jobs_style_reply$jobs_style_piece\n",
        "            case $jobs_style_reply in\n",
        "                *\"$jobs_style_bel\"|*\"$jobs_style_esc\\\\\") break ;;\n",
        "                '') ;;\n",
        "                \"$jobs_style_esc\"*) ;;\n",
        "                *) break ;;\n",
        "            esac\n",
        "        done\n",
        "        case $jobs_style_reply in\n",
        "            \"$jobs_style_esc]$jobs_style_query_key;rgb:\"*\"$jobs_style_bel\")\n",
        "                jobs_style_rgb=${jobs_style_reply#\"$jobs_style_esc]$jobs_style_query_key;rgb:\"}\n",
        "                jobs_style_rgb=${jobs_style_rgb%\"$jobs_style_bel\"}\n",
        "                ;;\n",
        "            \"$jobs_style_esc]$jobs_style_query_key;rgb:\"*\"$jobs_style_esc\\\\\")\n",
        "                jobs_style_rgb=${jobs_style_reply#\"$jobs_style_esc]$jobs_style_query_key;rgb:\"}\n",
        "                jobs_style_rgb=${jobs_style_rgb%\"$jobs_style_esc\\\\\"}\n",
        "                ;;\n",
        "            *) return 1 ;;\n",
        "        esac\n",
        "        jobs_style_normalized=$(printf '%s\\n' \"$jobs_style_rgb\" | LC_ALL=C awk -F/ '\n",
        "            NF != 3 { exit 1 }\n",
        "            {\n",
        "                for (i = 1; i <= 3; i++) {\n",
        "                    h = tolower($i)\n",
        "                    if (length(h) < 1 || length(h) > 4 || h ~ /[^0-9a-f]/) exit 1\n",
        "                    n = 0\n",
        "                    for (j = 1; j <= length(h); j++) n = n * 16 + index(\"0123456789abcdef\", substr(h, j, 1)) - 1\n",
        "                    value[i] = int(n * 65535 / (16 ^ length(h) - 1) + 0.5)\n",
        "                }\n",
        "                printf \"%d/%d/%d\", value[1], value[2], value[3]\n",
        "            }\n",
        "        ') || return 1\n",
        "        [ -n \"$jobs_style_normalized\" ]\n",
        "    }\n",
        "    # 查询可用不代表终端允许改色，按目标值核对实际生效结果。\n",
        "    jobs_terminal_style_accepts_target() {\n",
        "        jobs_style_requested_hex=''\n",
        "        case $1 in\n",
        "            10|12) jobs_style_requested_hex=ffffff ;;\n",
        "            11) jobs_style_requested_hex=000000 ;;\n",
        "            '4;'*)\n",
        "                jobs_style_requested_index=0\n",
        "                for jobs_style_requested_color in 000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff; do\n",
        "                    if [ \"4;$jobs_style_requested_index\" = \"$1\" ]; then\n",
        "                        jobs_style_requested_hex=$jobs_style_requested_color\n",
        "                        break\n",
        "                    fi\n",
        "                    jobs_style_requested_index=$((jobs_style_requested_index + 1))\n",
        "                done\n",
        "                ;;\n",
        "        esac\n",
        "        [ -n \"$jobs_style_requested_hex\" ] || return 1\n",
        "        printf '%s|%s\\n' \"$jobs_style_normalized\" \"$jobs_style_requested_hex\" | LC_ALL=C awk -F'|' '\n",
        "            function hexbyte(h) {\n",
        "                return (index(\"0123456789abcdef\", substr(h, 1, 1)) - 1) * 16 + index(\"0123456789abcdef\", substr(h, 2, 1)) - 1\n",
        "            }\n",
        "            {\n",
        "                if (split($1, actual, \"/\") != 3 || length($2) != 6) exit 1\n",
        "                for (i = 1; i <= 3; i++) {\n",
        "                    difference = actual[i] - hexbyte(substr($2, i * 2 - 1, 2)) * 257\n",
        "                    if (difference < -255 || difference > 255) exit 1\n",
        "                }\n",
        "            }\n",
        "        '\n",
        "    }\n",
        "    # 检测到后续改色时只恢复仍由本次保护持有的项，保留独立恢复入口。\n",
        "    jobs_terminal_style_cleanup() {\n",
        "        jobs_style_result=$1\n",
        "        trap '' HUP INT TERM\n",
        "        if [ \"$jobs_style_query_active\" = 1 ]; then\n",
        "            stty \"$jobs_style_stty\" 2>/dev/null < /dev/tty || :\n",
        "            jobs_style_query_active=0\n",
        "        fi\n",
        "        if [ \"$jobs_style_changed\" = 1 ]; then\n",
        "            jobs_style_cleanup_ok=0\n",
        "            jobs_style_conflicts=''\n",
        "            jobs_style_restore_safe=''\n",
        "            if [ \"$jobs_style_applied_complete\" = 1 ]; then\n",
        "                jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_style_stty=''\n",
        "                if [ -n \"$jobs_style_stty\" ] && stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then\n",
        "                    jobs_style_query_active=1\n",
        "                    jobs_style_cleanup_ok=1\n",
        "                    while IFS='|' read -r jobs_style_key jobs_style_expected jobs_style_original; do\n",
        "                        [ -n \"$jobs_style_key\" ] || continue\n",
        "                        if ! jobs_terminal_style_query \"$jobs_style_key\"; then\n",
        "                            jobs_style_cleanup_ok=0\n",
        "                            break\n",
        "                        fi\n",
        "                        if [ \"$jobs_style_normalized\" = \"$jobs_style_expected\" ]; then\n",
        "                            jobs_style_restore_safe=$jobs_style_restore_safe$jobs_style_original\n",
        "                        else\n",
        "                            jobs_style_conflicts=\"$jobs_style_conflicts $jobs_style_key\"\n",
        "                        fi\n",
        "                    done <<JOBS_STYLE_APPLIED\n",
        "$jobs_style_applied_rows\n",
        "JOBS_STYLE_APPLIED\n",
        "                    stty \"$jobs_style_stty\" 2>/dev/null < /dev/tty || jobs_style_cleanup_ok=0\n",
        "                    jobs_style_query_active=0\n",
        "                fi\n",
        "            fi\n",
        "            if [ \"$jobs_style_cleanup_ok\" = 1 ] && printf '%s\\033[0m' \"$jobs_style_restore_safe\" > /dev/tty; then\n",
        "                if [ -z \"$jobs_style_conflicts\" ]; then\n",
        "                    rm -f \"$jobs_style_recovery\"\n",
        "                    rmdir \"${jobs_style_recovery%/*}\" 2>/dev/null || :\n",
        "                else\n",
        "                    printf '检测到运行期间的配色变更，已保留这些项：%s\\n' \"$jobs_style_conflicts\" >&2\n",
        "                    printf '确认要覆盖后续改色时才使用恢复入口：sh \"%s\"\\n' \"$jobs_style_recovery\" >&2\n",
        "                    [ \"$jobs_style_result\" -ne 0 ] || jobs_style_result=1\n",
        "                fi\n",
        "            else\n",
        "                printf '终端配色未能安全自动恢复；确认覆盖当前配色后可运行：sh \"%s\"\\n' \"$jobs_style_recovery\" >&2\n",
        "                [ \"$jobs_style_result\" -ne 0 ] || jobs_style_result=1\n",
        "            fi\n",
        "        fi\n",
        "        if [ \"${2:-}\" = continue ]; then\n",
        "            jobs_style_cleanup_status=$jobs_style_result\n",
        "            return 0\n",
        "        fi\n",
        "        exit \"$jobs_style_result\"\n",
        "    }\n",
        "    trap 'jobs_terminal_style_cleanup \"$jobs_style_exit_status\"' 0\n",
        "    trap 'jobs_style_exit_status=129; exit 129' HUP\n",
        "    trap 'jobs_style_exit_status=130; exit 130' INT\n",
        "    trap 'jobs_style_exit_status=143; exit 143' TERM\n",
        "    if ! stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then\n",
        "        jobs_terminal_style_plain \"$@\"\n",
        "    fi\n",
        "    jobs_style_query_active=1\n",
        "    jobs_style_probe_ok=1\n",
        "    for jobs_style_key in 10 11 12 '4;0' '4;1' '4;2' '4;3' '4;4' '4;5' '4;6' '4;7' '4;8' '4;9' '4;10' '4;11' '4;12' '4;13' '4;14' '4;15'; do\n",
        "        if ! jobs_terminal_style_query \"$jobs_style_key\"; then\n",
        "            jobs_style_probe_ok=0\n",
        "            break\n",
        "        fi\n",
        "        jobs_style_saved=$jobs_style_saved$jobs_style_reply\n",
        "        jobs_style_saved_rows=\"$jobs_style_saved_rows$jobs_style_key|$jobs_style_reply\n",
        "\"\n",
        "    done\n",
        "    stty \"$jobs_style_stty\" 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }\n",
        "    jobs_style_query_active=0\n",
        "    if [ \"$jobs_style_probe_ok\" != 1 ]; then\n",
        "        printf '%s\\n' '终端不支持完整配色保存，或启动时收到其它输入；保留原配色并使用纯文本。' >&2\n",
        "        jobs_terminal_style_plain \"$@\"\n",
        "    fi\n",
        "    jobs_style_recovery_dir=$(umask 077; mktemp -d \"${TMPDIR:-/tmp}/jobs-terminal-style.XXXXXX\") || jobs_terminal_style_plain \"$@\"\n",
        "    jobs_style_recovery=$jobs_style_recovery_dir/restore.sh\n",
        "    if ! (umask 077; {\n",
        "        printf '#!/bin/sh\\n'\n",
        "        printf '[ -t 0 ] && [ \"$(tty)\" = '\\''%s'\\'' ] || { printf '\\''请在原终端运行恢复入口。\\\\n'\\'' >&2; exit 1; }\\n' \"$jobs_style_tty\"\n",
        "        printf 'printf '\\''本操作会覆盖此终端当前配色。确认恢复脚本启动前的配色，请输入 YES：'\\'' >&2\\n'\n",
        "        printf 'IFS= read -r jobs_restore_choice\\n[ \"$jobs_restore_choice\" = YES ] || exit 1\\n'\n",
        "        printf 'printf '\\''%%s\\\\033[0m'\\'' '\\''%s'\\'' > /dev/tty\\n' \"$jobs_style_saved\"\n",
        "    } > \"$jobs_style_recovery\"); then\n",
        "        printf '%s\\n' '无法保存终端配色恢复入口；保留原配色并使用纯文本。' >&2\n",
        "        jobs_terminal_style_plain \"$@\"\n",
        "    fi\n",
        "    printf '正在准备本次终端临时配色；强退后恢复入口：sh \"%s\"\\n' \"$jobs_style_recovery\" >&2\n",
        "    jobs_style_changed=1\n",
        "    printf '\\033]10;#ffffff\\007\\033]11;#000000\\007\\033]12;#ffffff\\007' > /dev/tty\n",
        "    jobs_style_index=0\n",
        "    for jobs_style_color in 000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff; do\n",
        "        printf '\\033]4;%s;#%s\\007' \"$jobs_style_index\" \"$jobs_style_color\" > /dev/tty\n",
        "        jobs_style_index=$((jobs_style_index + 1))\n",
        "    done\n",
        "    printf '\\033[0m' > /dev/tty\n",
        "    jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || { jobs_style_exit_status=1; exit 1; }\n",
        "    stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }\n",
        "    jobs_style_query_active=1\n",
        "    jobs_style_probe_ok=1\n",
        "    jobs_style_targets_ok=1\n",
        "    while IFS='|' read -r jobs_style_key jobs_style_original; do\n",
        "        [ -n \"$jobs_style_key\" ] || continue\n",
        "        if ! jobs_terminal_style_query \"$jobs_style_key\"; then\n",
        "            jobs_style_probe_ok=0\n",
        "            break\n",
        "        fi\n",
        "        jobs_style_applied_rows=\"$jobs_style_applied_rows$jobs_style_key|$jobs_style_normalized|$jobs_style_original\n",
        "\"\n",
        "        if ! jobs_terminal_style_accepts_target \"$jobs_style_key\"; then\n",
        "            jobs_style_targets_ok=0\n",
        "        fi\n",
        "    done <<JOBS_STYLE_ORIGINAL\n",
        "$jobs_style_saved_rows\n",
        "JOBS_STYLE_ORIGINAL\n",
        "    stty \"$jobs_style_stty\" 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }\n",
        "    jobs_style_query_active=0\n",
        "    if [ \"$jobs_style_probe_ok\" != 1 ]; then\n",
        "        printf '%s\\n' '无法核实本次临时配色，已停止启动业务。' >&2\n",
        "        jobs_style_exit_status=1\n",
        "        exit 1\n",
        "    fi\n",
        "    jobs_style_applied_complete=1\n",
        "    if [ \"$jobs_style_targets_ok\" != 1 ]; then\n",
        "        jobs_terminal_style_cleanup 0 continue\n",
        "        jobs_style_changed=0\n",
        "        if [ \"$jobs_style_cleanup_status\" != 0 ]; then\n",
        "            jobs_style_exit_status=1\n",
        "            exit 1\n",
        "        fi\n",
        "        trap 'jobs_style_exit_status=129; exit 129' HUP\n",
        "        trap 'jobs_style_exit_status=130; exit 130' INT\n",
        "        trap 'jobs_style_exit_status=143; exit 143' TERM\n",
        "        printf '%s\\n' '终端未接受本次配色，已恢复原配色并使用纯文本。' >&2\n",
        "        jobs_terminal_style_plain \"$@\"\n",
        "    fi\n",
        "    printf '%s\\n' '本次终端已临时使用黑底白字。' >&2\n",
        "    JOBS_TERMINAL_STYLE_TTY=$jobs_style_tty\n",
        "    JOBS_TERMINAL_STYLE_OWNER=$$\n",
        "    export JOBS_TERMINAL_STYLE_TTY JOBS_TERMINAL_STYLE_OWNER\n",
        "    if \"$@\"; then\n",
        "        jobs_style_exit_status=0\n",
        "    else\n",
        "        jobs_style_exit_status=$?\n",
        "    fi\n",
        "    exit \"$jobs_style_exit_status\"\n",
        "}\n",
      ].join('');
      jobsCommand = '/bin/sh';
      jobsCommandArguments = ['-c', jobsPOSIXSupervisor + '\njobs_terminal_style_run "$@"\n',
        'jobs-terminal-node', process.execPath, ...jobsArguments];
    }
    // Ctrl+C 同时送达前台进程组；父进程等监督器恢复配色后再结束。
    const jobsInterrupt = () => { jobsInterrupted = true; };
    process.on('SIGINT', jobsInterrupt);
    let jobsOutcome;
    try {
      jobsOutcome = await new Promise(resolve => {
        const jobsChild = jobsSpawn(jobsCommand, jobsCommandArguments, {
          stdio: 'inherit', env: jobsEnvironment, windowsHide: false
        });
        jobsChild.once('spawn', () => { jobsGuardianStarted = true; });
        jobsChild.once('error', error => resolve({ error }));
        jobsChild.once('close', (code, signal) => resolve({ code, signal }));
      });
    } finally {
      process.removeListener('SIGINT', jobsInterrupt);
    }
    if (jobsOutcome.error) throw jobsOutcome.error;
    if (jobsWindowsReceipt && !jobsFS.existsSync(jobsWindowsReceipt)) {
      jobsCleanupTemporary();
      if (jobsInterrupted || jobsOutcome.signal || [129, 130, 143].includes(jobsOutcome.code)) {
        const jobsSignalNumber = jobsOS.constants.signals[jobsOutcome.signal];
        process.exit(jobsInterrupted ? 130 : jobsOutcome.code ?? (jobsSignalNumber ? 128 + jobsSignalNumber : 1));
      }
      process.env.NO_COLOR = '1';
      process.env.PLAIN_OUTPUT = '1';
      console.error('[Jobs] PowerShell 监督器未能启动业务，保留原策略并使用纯文本。');
      return;
    }
    jobsCleanupTemporary();
    const jobsSignalNumber = jobsOS.constants.signals[jobsOutcome.signal];
    process.exit(jobsOutcome.code ?? (jobsSignalNumber ? 128 + jobsSignalNumber : 1));
  } catch (jobsError) {
    jobsCleanupTemporary();
    if (jobsGuardianStarted) {
      console.error(`[Jobs] 终端监督器失败，保留业务执行结果：${jobsError.message}`);
      process.exit(1);
    }
    process.env.NO_COLOR = '1';
    process.env.PLAIN_OUTPUT = '1';
    console.error(`[Jobs] 终端配色保护不可用，使用纯文本：${jobsError.message}`);
  }
}
await jobsTerminalStyleBootstrap(import.meta.url);
// <<< Jobs terminal style protection v1 <<<

const configDir = path.dirname(fileURLToPath(import.meta.url));
const projectDir = path.resolve(configDir, '../..');
const action = process.argv[2];
const settingsFile = path.join(configDir, 'deploy.settings.json');
const templateFile = path.join(configDir, 'wrangler.json');
const placeholder = '00000000-0000-0000-0000-000000000000';

function readJSON(file) {
  return JSON.parse(fs.readFileSync(file, 'utf8'));
}

function settings() {
  const value = readJSON(settingsFile);
  if (value.account_id && !/^[a-f0-9]{32}$/i.test(value.account_id)) throw new Error('account_id 必须是 32 位十六进制 ID。');
  if (!/^[a-z0-9][a-z0-9-]{0,62}$/.test(value.worker_name ?? '')) throw new Error('worker_name 只能包含小写字母、数字和连字符，最长 63 位。');
  if (!/^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$/.test(value.database_name ?? '')) throw new Error('database_name 格式不正确。');
  if (value.custom_domain) {
    if (typeof value.custom_domain !== 'string' || value.custom_domain.length > 253 || !/^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z](?:[a-z0-9-]{0,61}[a-z0-9])?$/i.test(value.custom_domain)) throw new Error('custom_domain 只能是无协议、路径、端口或通配符的完整域名。');
    value.custom_domain = value.custom_domain.toLowerCase();
  }
  return value;
}

function readStdinJSON() {
  return JSON.parse(fs.readFileSync(0, 'utf8'));
}

function makeConfig(databaseID, accountID) {
  const input = settings();
  const config = readJSON(templateFile);
  const directory = path.join(projectDir, '.deploy');
  // Wrangler 按配置文件的位置解析路径，生成发布配置时保持与本地模板指向同一份资源。
  const rebase = file => path.relative(directory, path.resolve(configDir, file)).split(path.sep).join('/');
  const selectedAccount = accountID || input.account_id;
  if (!/^[a-f0-9]{32}$/i.test(selectedAccount ?? '')) throw new Error('尚未选择有效 Cloudflare 账户。');
  if (!/^[a-f0-9-]{36}$/i.test(databaseID ?? '')) throw new Error('D1 database_id 格式不正确。');
  config.account_id = selectedAccount;
  config.name = input.worker_name;
  config.$schema = rebase(config.$schema);
  config.main = rebase(config.main);
  config.assets.directory = rebase(config.assets.directory);
  delete config.route;
  config.routes = input.custom_domain ? [{ pattern: input.custom_domain, custom_domain: true }] : [];
  config.d1_databases = [{ binding: 'DB', database_name: input.database_name, database_id: databaseID, migrations_dir: rebase(config.d1_databases[0].migrations_dir) }];
  fs.mkdirSync(directory, { recursive: true, mode: 0o700 });
  fs.writeFileSync(path.join(directory, 'wrangler.json'), `${JSON.stringify(config, null, 2)}\n`, { mode: 0o600 });
}

try {
  switch (action) {
    case 'settings': {
      const value = settings();
      console.log([value.account_id || '', value.worker_name, value.database_name].join('\t'));
      break;
    }
    case 'check': {
      const value = settings();
      const config = readJSON(templateFile);
      if (config.assets?.binding !== 'ASSETS' || config.d1_databases?.[0]?.binding !== 'DB') throw new Error('wrangler.json 必须声明 ASSETS 和 DB。');
      if (path.resolve(configDir, config.assets.directory) !== path.join(projectDir, '.web-build')) throw new Error('Worker 只能发布本项目 .web-build。');
      if (!fs.statSync(path.resolve(configDir, config.main)).isFile() || !fs.statSync(path.resolve(configDir, config.d1_databases[0].migrations_dir)).isDirectory()) {
        throw new Error('Worker 入口或迁移目录无效。');
      }
      for (const file of ['package.json', 'package-lock.json', '工具/build-assets.mjs', '部署/Cloudflare/domain-binding.mjs', '部署/Cloudflare/public-site.json']) {
        if (!fs.existsSync(path.join(projectDir, file))) throw new Error(`缺少 ${file}`);
      }
      console.log(`Worker: ${value.worker_name}\n数据库: ${value.database_name}\n账户: ${value.account_id || '部署时选择'}\n独立域名: ${value.custom_domain || '未配置，使用 workers.dev'}`);
      break;
    }
    case 'check-deps': {
      const pkg = readJSON(path.join(projectDir, 'package.json'));
      for (const [name, version] of Object.entries({ ...pkg.dependencies, ...pkg.devDependencies })) {
        const installed = readJSON(path.join(projectDir, 'node_modules', name, 'package.json'));
        if (installed.version !== version) throw new Error(`${name} 版本不一致，需要 npm ci。`);
      }
      break;
    }
    case 'accounts': {
      const data = readStdinJSON();
      for (const entry of data.accounts ?? data.user?.accounts ?? []) {
        if (/^[a-f0-9]{32}$/i.test(entry.id ?? '')) console.log(`${entry.id}\t${String(entry.name ?? entry.id).replace(/[\r\n\t]/g, ' ')}`);
      }
      break;
    }
    case 'assert-account': {
      const target = process.argv[3];
      const data = readStdinJSON();
      const accounts = data.accounts ?? data.user?.accounts ?? [];
      if (!accounts.some((entry) => entry.id === target)) throw new Error('当前登录账户无权访问 deploy.settings.json 指定的 account_id。');
      break;
    }
    case 'config':
      makeConfig(process.argv[3] || placeholder, process.argv[4]);
      break;
    case 'upload-config': {
      const config = readJSON(path.join(projectDir, '.deploy', 'wrangler.json'));
      delete config.route;
      config.routes = [];
      fs.writeFileSync(path.join(projectDir, '.deploy', 'worker-upload.json'), `${JSON.stringify(config, null, 2)}\n`, { mode: 0o600 });
      break;
    }
    case 'bind-domain': {
      const value = settings();
      if (value.custom_domain) {
        const { bindCustomDomain } = await import('./domain-binding.mjs');
        await bindCustomDomain(projectDir, value, process.argv[3] || '');
      }
      break;
    }
    case 'mark-pending': {
      const value = settings();
      const config = readJSON(path.join(projectDir, '.deploy', 'wrangler.json'));
      fs.writeFileSync(path.join(projectDir, '.deploy', 'pending-deployment.json'), `${JSON.stringify({ worker: value.worker_name, account_id: config.account_id, project_dir: fs.realpathSync(projectDir), status: 'pending', created_at: new Date().toISOString() }, null, 2)}\n`, { mode: 0o600 });
      break;
    }
    case 'database-id': {
      const input = readStdinJSON();
      const rows = Array.isArray(input) ? input : input.result ?? [];
      const found = rows.filter((entry) => entry.name === settings().database_name);
      if (found.length > 1) throw new Error('找到多个同名数据库，请在 Cloudflare 控制台核对。');
      const value = found[0]?.uuid ?? found[0]?.id ?? '';
      if (value && !/^[a-f0-9-]{36}$/i.test(value)) throw new Error('数据库返回的 ID 无效。');
      console.log(value);
      break;
    }
    case 'url': {
      const text = fs.readFileSync(0, 'utf8');
      const input = settings();
      const worker = input.worker_name;
      if (input.custom_domain) {
        const candidate = `https://${input.custom_domain}`;
        const urls = text.match(/https:\/\/[a-zA-Z0-9.-]+\b/g) ?? [];
        if (!urls.includes(candidate)) throw new Error('部署输出没有已绑定的目标自定义域名，停止健康检查。');
        console.log(candidate);
        break;
      }
      const urls = text.match(/https:\/\/[a-zA-Z0-9.-]+\.workers\.dev\b/g) ?? [];
      const value = urls.find((entry) => new URL(entry).hostname.startsWith(`${worker}.`));
      if (!value) throw new Error('部署输出没有预期 Worker 的 workers.dev URL。');
      console.log(value);
      break;
    }
    case 'save-deployment': {
      const url = process.argv[3];
      const checkedVia = process.argv[4] || 'unknown';
      const directResult = process.argv[5] || 'unknown';
      if (!['unknown', 'direct', 'system-proxy'].includes(checkedVia) || !['unknown', 'true', 'false'].includes(directResult)) throw new Error('部署验证方式或直连结果不正确。');
      const parsed = new URL(url);
      const input = settings();
      const validHost = parsed.hostname === input.custom_domain || (parsed.hostname.startsWith(`${input.worker_name}.`) && parsed.hostname.endsWith('.workers.dev'));
      if (parsed.protocol !== 'https:' || !validHost || parsed.username || parsed.password || parsed.search || parsed.hash || parsed.pathname !== '/') throw new Error('部署地址必须是匹配目标 Worker 或精确自定义域名、无参数的 HTTPS 根站地址。');
      const config = readJSON(path.join(projectDir, '.deploy', 'wrangler.json'));
      const recordFile = path.join(projectDir, '.deployment.json');
      const previous = fs.existsSync(recordFile) ? readJSON(recordFile) : {};
      if (!previous || typeof previous !== 'object' || Array.isArray(previous)) throw new Error('已有部署记录格式不正确，停止保存，保留原文件。');
      const checkedAt = new Date().toISOString();
      const validation = {
        ...(previous.validation && typeof previous.validation === 'object' && !Array.isArray(previous.validation) ? previous.validation : {}),
        checkedVia,
        directWithoutExplicitProxy: directResult === 'unknown' ? null : directResult === 'true',
        mobileVerified: false,
        checkedAt,
      };
      fs.writeFileSync(recordFile, `${JSON.stringify({ ...previous, url: parsed.origin, worker: config.name, account_id: config.account_id, database_id: config.d1_databases[0].database_id, project_dir: fs.realpathSync(projectDir), custom_domain: input.custom_domain || null, deployed_at: checkedAt, validation }, null, 2)}\n`, { mode: 0o600 });
      fs.writeFileSync(path.join(configDir, 'public-site.json'), `${JSON.stringify({ url: parsed.origin }, null, 2)}\n`, { mode: 0o644 });
      break;
    }
    case 'owns-worker': {
      const value = settings();
      const configured = readJSON(path.join(projectDir, '.deploy', 'wrangler.json'));
      const matches = (record) => record.worker === value.worker_name && record.account_id === configured.account_id;
      let valid = false;
      try { valid = matches(readJSON(path.join(projectDir, '.deployment.json'))); } catch {}
      if (!valid) {
        try {
          const pending = readJSON(path.join(projectDir, '.deploy', 'pending-deployment.json'));
          valid = matches(pending) && pending.status === 'pending' && pending.project_dir === fs.realpathSync(projectDir);
        } catch {}
      }
      if (!valid) throw new Error('本地部署记录与当前目标或项目目录不一致。');
      break;
    }
    default:
      throw new Error('未知部署配置命令。');
  }
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
