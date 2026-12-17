#!/bin/zsh
# 脚本自述：
# - 脚本名称：【MacOS】🚀部署到Cloudflare.command
# - 核心用途：检查本项目、复用或创建专属 D1 数据库，并部署到 Cloudflare Workers。
# - 影响范围：项目内依赖、.web-build、.build 与 .deploy 配置、指定 Cloudflare 账户下的同名 Worker / D1 及可选独立域名。
# - 运行提示：双击后回车执行，任意字符或 Ctrl+C 取消；首次登录由用户在浏览器亲自授权。

# >>> Jobs terminal style protection v1 >>>
# 临时保护当前终端配色，业务进程自行管理原有退出清理。
jobs_terminal_style_run() {
    # 无法可靠保存原色时，沿用脚本已有的纯文本约定。
    jobs_terminal_style_plain() {
        PLAIN_OUTPUT=1
        NO_COLOR=1
        FORCE_COLOR=0
        CLICOLOR=0
        ANSI_COLORS_DISABLED=1
        npm_config_color=false
        export PLAIN_OUTPUT NO_COLOR FORCE_COLOR CLICOLOR ANSI_COLORS_DISABLED npm_config_color
        if "$@"; then
            jobs_style_exit_status=0
        else
            jobs_style_exit_status=$?
        fi
        exit "$jobs_style_exit_status"
    }
    if [ ! -t 0 ] || [ ! -t 1 ] || [ -z "${TERM:-}" ] ||
       [ "${TERM:-}" = dumb ] || [ "${NO_COLOR+x}" = x ] ||
       [ "${PLAIN_OUTPUT:-0}" = 1 ] || [ "${IS_SOURCETREE_RUNTIME:-0}" = 1 ] ||
       env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        if "$@"; then
            jobs_style_exit_status=0
        else
            jobs_style_exit_status=$?
        fi
        exit "$jobs_style_exit_status"
    fi
    if [ -n "${TMUX:-}${STY:-}" ]; then
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_tty=$(tty 2>/dev/null) || jobs_terminal_style_plain "$@"
    if ! ps -o pgid= -o tpgid= -p "$$" 2>/dev/null |
         LC_ALL=C awk 'NF == 2 && $1 == $2 && $1 > 0 { foreground = 1 } END { exit !foreground }'; then
        jobs_terminal_style_plain "$@"
    fi
    case ${JOBS_TERMINAL_STYLE_OWNER:-} in
        ''|*[!0-9]*) ;;
        *)
            if [ "${JOBS_TERMINAL_STYLE_TTY:-}" = "$jobs_style_tty" ] &&
               kill -0 "$JOBS_TERMINAL_STYLE_OWNER" 2>/dev/null; then
                if "$@"; then
                    jobs_style_exit_status=0
                else
                    jobs_style_exit_status=$?
                fi
                exit "$jobs_style_exit_status"
            fi
            ;;
    esac
    jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_terminal_style_plain "$@"
    jobs_style_saved=''
    jobs_style_saved_rows=''
    jobs_style_applied_rows=''
    jobs_style_changed=0
    jobs_style_applied_complete=0
    jobs_style_query_active=0
    jobs_style_recovery=''
    jobs_style_exit_status=0
    jobs_style_esc=$(printf '\033')
    jobs_style_bel=$(printf '\007')
    # 只接受本次请求对应的 RGB 响应；非协议输入使本次探测失败。
    jobs_terminal_style_query() {
        jobs_style_query_key=$1
        printf '\033]%s;?\007' "$jobs_style_query_key" > /dev/tty || return 1
        jobs_style_reply=''
        for jobs_style_attempt in 1 2 3; do
            jobs_style_piece=$(dd bs=256 count=1 2>/dev/null < /dev/tty)
            jobs_style_reply=$jobs_style_reply$jobs_style_piece
            case $jobs_style_reply in
                *"$jobs_style_bel"|*"$jobs_style_esc\\") break ;;
                '') ;;
                "$jobs_style_esc"*) ;;
                *) break ;;
            esac
        done
        case $jobs_style_reply in
            "$jobs_style_esc]$jobs_style_query_key;rgb:"*"$jobs_style_bel")
                jobs_style_rgb=${jobs_style_reply#"$jobs_style_esc]$jobs_style_query_key;rgb:"}
                jobs_style_rgb=${jobs_style_rgb%"$jobs_style_bel"}
                ;;
            "$jobs_style_esc]$jobs_style_query_key;rgb:"*"$jobs_style_esc\\")
                jobs_style_rgb=${jobs_style_reply#"$jobs_style_esc]$jobs_style_query_key;rgb:"}
                jobs_style_rgb=${jobs_style_rgb%"$jobs_style_esc\\"}
                ;;
            *) return 1 ;;
        esac
        jobs_style_normalized=$(printf '%s\n' "$jobs_style_rgb" | LC_ALL=C awk -F/ '
            NF != 3 { exit 1 }
            {
                for (i = 1; i <= 3; i++) {
                    h = tolower($i)
                    if (length(h) < 1 || length(h) > 4 || h ~ /[^0-9a-f]/) exit 1
                    n = 0
                    for (j = 1; j <= length(h); j++) n = n * 16 + index("0123456789abcdef", substr(h, j, 1)) - 1
                    value[i] = int(n * 65535 / (16 ^ length(h) - 1) + 0.5)
                }
                printf "%d/%d/%d", value[1], value[2], value[3]
            }
        ') || return 1
        [ -n "$jobs_style_normalized" ]
    }
    # 查询可用不代表终端允许改色，按目标值核对实际生效结果。
    jobs_terminal_style_accepts_target() {
        jobs_style_requested_hex=''
        case $1 in
            10|12) jobs_style_requested_hex=ffffff ;;
            11) jobs_style_requested_hex=000000 ;;
            '4;'*)
                jobs_style_requested_index=0
                for jobs_style_requested_color in 000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff; do
                    if [ "4;$jobs_style_requested_index" = "$1" ]; then
                        jobs_style_requested_hex=$jobs_style_requested_color
                        break
                    fi
                    jobs_style_requested_index=$((jobs_style_requested_index + 1))
                done
                ;;
        esac
        [ -n "$jobs_style_requested_hex" ] || return 1
        printf '%s|%s\n' "$jobs_style_normalized" "$jobs_style_requested_hex" | LC_ALL=C awk -F'|' '
            function hexbyte(h) {
                return (index("0123456789abcdef", substr(h, 1, 1)) - 1) * 16 + index("0123456789abcdef", substr(h, 2, 1)) - 1
            }
            {
                if (split($1, actual, "/") != 3 || length($2) != 6) exit 1
                for (i = 1; i <= 3; i++) {
                    difference = actual[i] - hexbyte(substr($2, i * 2 - 1, 2)) * 257
                    if (difference < -255 || difference > 255) exit 1
                }
            }
        '
    }
    # 检测到后续改色时只恢复仍由本次保护持有的项，保留独立恢复入口。
    jobs_terminal_style_cleanup() {
        jobs_style_result=$1
        trap '' HUP INT TERM
        if [ "$jobs_style_query_active" = 1 ]; then
            stty "$jobs_style_stty" 2>/dev/null < /dev/tty || :
            jobs_style_query_active=0
        fi
        if [ "$jobs_style_changed" = 1 ]; then
            jobs_style_cleanup_ok=0
            jobs_style_conflicts=''
            jobs_style_restore_safe=''
            if [ "$jobs_style_applied_complete" = 1 ]; then
                jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_style_stty=''
                if [ -n "$jobs_style_stty" ] && stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
                    jobs_style_query_active=1
                    jobs_style_cleanup_ok=1
                    while IFS='|' read -r jobs_style_key jobs_style_expected jobs_style_original; do
                        [ -n "$jobs_style_key" ] || continue
                        if ! jobs_terminal_style_query "$jobs_style_key"; then
                            jobs_style_cleanup_ok=0
                            break
                        fi
                        if [ "$jobs_style_normalized" = "$jobs_style_expected" ]; then
                            jobs_style_restore_safe=$jobs_style_restore_safe$jobs_style_original
                        else
                            jobs_style_conflicts="$jobs_style_conflicts $jobs_style_key"
                        fi
                    done <<JOBS_STYLE_APPLIED
$jobs_style_applied_rows
JOBS_STYLE_APPLIED
                    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || jobs_style_cleanup_ok=0
                    jobs_style_query_active=0
                fi
            fi
            if [ "$jobs_style_cleanup_ok" = 1 ] && printf '%s\033[0m' "$jobs_style_restore_safe" > /dev/tty; then
                if [ -z "$jobs_style_conflicts" ]; then
                    rm -f "$jobs_style_recovery"
                    rmdir "${jobs_style_recovery%/*}" 2>/dev/null || :
                else
                    printf '检测到运行期间的配色变更，已保留这些项：%s\n' "$jobs_style_conflicts" >&2
                    printf '确认要覆盖后续改色时才使用恢复入口：sh "%s"\n' "$jobs_style_recovery" >&2
                    [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
                fi
            else
                printf '终端配色未能安全自动恢复；确认覆盖当前配色后可运行：sh "%s"\n' "$jobs_style_recovery" >&2
                [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
            fi
        fi
        if [ "${2:-}" = continue ]; then
            jobs_style_cleanup_status=$jobs_style_result
            return 0
        fi
        exit "$jobs_style_result"
    }
    trap 'jobs_terminal_style_cleanup "$jobs_style_exit_status"' 0
    trap 'jobs_style_exit_status=129; exit 129' HUP
    trap 'jobs_style_exit_status=130; exit 130' INT
    trap 'jobs_style_exit_status=143; exit 143' TERM
    if ! stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_query_active=1
    jobs_style_probe_ok=1
    for jobs_style_key in 10 11 12 '4;0' '4;1' '4;2' '4;3' '4;4' '4;5' '4;6' '4;7' '4;8' '4;9' '4;10' '4;11' '4;12' '4;13' '4;14' '4;15'; do
        if ! jobs_terminal_style_query "$jobs_style_key"; then
            jobs_style_probe_ok=0
            break
        fi
        jobs_style_saved=$jobs_style_saved$jobs_style_reply
        jobs_style_saved_rows="$jobs_style_saved_rows$jobs_style_key|$jobs_style_reply
"
    done
    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=0
    if [ "$jobs_style_probe_ok" != 1 ]; then
        printf '%s\n' '终端不支持完整配色保存，或启动时收到其它输入；保留原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_recovery_dir=$(umask 077; mktemp -d "${TMPDIR:-/tmp}/jobs-terminal-style.XXXXXX") || jobs_terminal_style_plain "$@"
    jobs_style_recovery=$jobs_style_recovery_dir/restore.sh
    if ! (umask 077; {
        printf '#!/bin/sh\n'
        printf '[ -t 0 ] && [ "$(tty)" = '\''%s'\'' ] || { printf '\''请在原终端运行恢复入口。\\n'\'' >&2; exit 1; }\n' "$jobs_style_tty"
        printf 'printf '\''本操作会覆盖此终端当前配色。确认恢复脚本启动前的配色，请输入全大写 YES（区分大小写）：'\'' >&2\n'
        printf 'IFS= read -r jobs_restore_choice\n[ "$jobs_restore_choice" = YES ] || exit 1\n'
        printf 'printf '\''%%s\\033[0m'\'' '\''%s'\'' > /dev/tty\n' "$jobs_style_saved"
    } > "$jobs_style_recovery"); then
        printf '%s\n' '无法保存终端配色恢复入口；保留原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    printf '正在准备本次终端临时配色；强退后恢复入口：sh "%s"\n' "$jobs_style_recovery" >&2
    jobs_style_changed=1
    printf '\033]10;#ffffff\007\033]11;#000000\007\033]12;#ffffff\007' > /dev/tty
    jobs_style_index=0
    for jobs_style_color in 000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff; do
        printf '\033]4;%s;#%s\007' "$jobs_style_index" "$jobs_style_color" > /dev/tty
        jobs_style_index=$((jobs_style_index + 1))
    done
    printf '\033[0m' > /dev/tty
    jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || { jobs_style_exit_status=1; exit 1; }
    stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=1
    jobs_style_probe_ok=1
    jobs_style_targets_ok=1
    while IFS='|' read -r jobs_style_key jobs_style_original; do
        [ -n "$jobs_style_key" ] || continue
        if ! jobs_terminal_style_query "$jobs_style_key"; then
            jobs_style_probe_ok=0
            break
        fi
        jobs_style_applied_rows="$jobs_style_applied_rows$jobs_style_key|$jobs_style_normalized|$jobs_style_original
"
        if ! jobs_terminal_style_accepts_target "$jobs_style_key"; then
            jobs_style_targets_ok=0
        fi
    done <<JOBS_STYLE_ORIGINAL
$jobs_style_saved_rows
JOBS_STYLE_ORIGINAL
    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=0
    if [ "$jobs_style_probe_ok" != 1 ]; then
        printf '%s\n' '无法核实本次临时配色，已停止启动业务。' >&2
        jobs_style_exit_status=1
        exit 1
    fi
    jobs_style_applied_complete=1
    if [ "$jobs_style_targets_ok" != 1 ]; then
        jobs_terminal_style_cleanup 0 continue
        jobs_style_changed=0
        if [ "$jobs_style_cleanup_status" != 0 ]; then
            jobs_style_exit_status=1
            exit 1
        fi
        trap 'jobs_style_exit_status=129; exit 129' HUP
        trap 'jobs_style_exit_status=130; exit 130' INT
        trap 'jobs_style_exit_status=143; exit 143' TERM
        printf '%s\n' '终端未接受本次配色，已恢复原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    printf '%s\n' '本次终端已临时使用黑底白字。' >&2
    JOBS_TERMINAL_STYLE_TTY=$jobs_style_tty
    JOBS_TERMINAL_STYLE_OWNER=$$
    export JOBS_TERMINAL_STYLE_TTY JOBS_TERMINAL_STYLE_OWNER
    if "$@"; then
        jobs_style_exit_status=0
    else
        jobs_style_exit_status=$?
    fi
    exit "$jobs_style_exit_status"
}
# 仅监督直接执行的入口；被 source 时不切换配色、不重新执行业务。
jobs_terminal_style_bootstrap() {
    jobs_style_bootstrap_script=$1
    shift
    if [ -n "${ZSH_VERSION:-}" ]; then
        case ${ZSH_EVAL_CONTEXT:-} in
            *:file|*:file:*) return 0 ;;
        esac
    elif [ -n "${BASH_VERSION:-}" ] && [ "${BASH_SOURCE:-$jobs_style_bootstrap_script}" != "$jobs_style_bootstrap_script" ]; then
        return 0
    fi
    if [ "${JOBS_TERMINAL_STYLE_REEXEC:-}" = "$jobs_style_bootstrap_script" ]; then
        unset JOBS_TERMINAL_STYLE_REEXEC
        return 0
    fi
    if [ ! -t 0 ] || [ ! -t 1 ] || [ -z "${TERM:-}" ] ||
       [ "${TERM:-}" = dumb ] || [ "${NO_COLOR+x}" = x ] ||
       [ "${PLAIN_OUTPUT:-0}" = 1 ] || [ "${IS_SOURCETREE_RUNTIME:-0}" = 1 ] ||
       [ -n "${TMUX:-}${STY:-}" ] ||
       env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        return 0
    fi
    case ${JOBS_TERMINAL_STYLE_OWNER:-} in
        ''|*[!0-9]*) ;;
        *)
            if kill -0 "$JOBS_TERMINAL_STYLE_OWNER" 2>/dev/null &&
               [ "${JOBS_TERMINAL_STYLE_TTY:-}" = "$(tty 2>/dev/null)" ]; then
                return 0
            fi
            ;;
    esac
    JOBS_TERMINAL_STYLE_REEXEC=$jobs_style_bootstrap_script
    export JOBS_TERMINAL_STYLE_REEXEC
    jobs_terminal_style_run /bin/zsh "$jobs_style_bootstrap_script" "$@"
    jobs_style_bootstrap_result=$?
    exit "$jobs_style_bootstrap_result"
}
jobs_terminal_style_bootstrap "$0" "$@"
# <<< Jobs terminal style protection v1 <<<

# JOBS_INPUT_CHOICE_STYLE_BEGIN
# 只负责显示，不读取答案或改变业务模式。
jobs_prompt_color_ready() {
  [ -z "${NO_COLOR+x}" ] && [ -n "${TERM:-}" ] && [ "${TERM:-}" != dumb ] &&
    [ "${PLAIN_OUTPUT:-0}" != 1 ] && [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ] &&
    ! env | LC_ALL=C grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null
}
# 仅显式等待输入的提示加粗；普通终端消息保留原有颜色。
jobs_prompt_format() {
  /usr/bin/awk -v mode="${1:-plain}" -v frame="${2:-0}" '
    function render(text) {
      if (mode == "original") return text
      gsub(esc "\\[[0-9;:]*m", "", text)
      if (mode == "prompt" && length(text)) return esc "[1;31m" text esc "[0m"
      return text
    }
    BEGIN { esc = sprintf("%c", 27); first = 1 }
    {
      if (frame == 1) {
        if (!first) printf "%s\n", render(pending)
        pending = $0
      } else {
        if (!first) printf "\n"
        printf "%s", render($0)
      }
      first = 0
    }
    END {
      if (frame == 1 && !first) {
        sub(sprintf("%c", 1) "$", "", pending)
        printf "%s", render(pending)
      }
    }
  '
}
# read 的提示输出到 stderr；命令替换内 stdout 是管道。
jobs_prompt_render() {
  local mode=plain
  if [ -t 0 ] && [ -t 2 ] && jobs_prompt_color_ready; then mode=prompt; fi
  printf '%s' "$1" | jobs_prompt_format "$mode"
}
# 保留原末尾换行，过滤器只消费本轮追加的最后一个结束标记。
jobs_prompt_filter() {
  local mode=plain
  if [ -t 1 ] && jobs_prompt_color_ready; then mode="${1:-prompt}"; fi
  { /bin/cat; printf '\001'; } | jobs_prompt_format "$mode" 1
}
# 仅包装原 printf/echo/print 展示，原参数、尾换行与显示命令退出码保持不变。
jobs_prompt_output() {
  local jobs_prompt_status=0 jobs_prompt_stderr=0 jobs_prompt_arg="" jobs_prompt_previous=""
  local jobs_prompt_mode=plain
  if [ -t 0 ]; then jobs_prompt_mode=prompt; fi
  if [ "${1:-}" = print ]; then
    for jobs_prompt_arg in "$@"; do
      case "$jobs_prompt_arg" in -?*u2*|-u2) jobs_prompt_stderr=1 ;; esac
      if [ "$jobs_prompt_previous" = -u ] && [ "$jobs_prompt_arg" = 2 ]; then jobs_prompt_stderr=1; fi
      jobs_prompt_previous="$jobs_prompt_arg"
      [ "$jobs_prompt_arg" != -- ] || break
    done
  fi
  if [ -n "${ZSH_VERSION:-}" ]; then
    if [ "$jobs_prompt_stderr" = 1 ]; then
      "$@" 2>&1 | jobs_prompt_filter "$jobs_prompt_mode" >&2
      jobs_prompt_status=$(( ${pipestatus[1]} != 0 ? ${pipestatus[1]} : ${pipestatus[2]} ))
    else
      "$@" | jobs_prompt_filter "$jobs_prompt_mode"
      jobs_prompt_status=$(( ${pipestatus[1]} != 0 ? ${pipestatus[1]} : ${pipestatus[2]} ))
    fi
  elif [ -n "${BASH_VERSION:-}" ]; then
    "$@" | jobs_prompt_filter "$jobs_prompt_mode"
    jobs_prompt_status=$(( ${PIPESTATUS[0]} != 0 ? ${PIPESTATUS[0]} : ${PIPESTATUS[1]} ))
  else
    "$@" | jobs_prompt_filter "$jobs_prompt_mode"
    jobs_prompt_status=$?
  fi
  return "$jobs_prompt_status"
}
# 同步保留纯文本日志与终端普通消息颜色。
jobs_prompt_tee() {
  local jobs_prompt_log="$1" jobs_prompt_line="" jobs_prompt_newline=0
  while :; do
    jobs_prompt_line=""
    if IFS= read -r jobs_prompt_line; then jobs_prompt_newline=1; else jobs_prompt_newline=0; [ -n "$jobs_prompt_line" ] || break; fi
    if [ "$jobs_prompt_newline" = 1 ]; then
      { printf '%s\n' "$jobs_prompt_line"; printf '\001'; } | jobs_prompt_format plain 1 >> "$jobs_prompt_log" || return $?
      printf '%s\n' "$jobs_prompt_line" | jobs_prompt_filter original || return $?
    else
      { printf '%s' "$jobs_prompt_line"; printf '\001'; } | jobs_prompt_format plain 1 >> "$jobs_prompt_log" || return $?
      printf '%s' "$jobs_prompt_line" | jobs_prompt_filter original || return $?
    fi
  done
}
jobs_url_format() {
  LC_ALL=en_US.UTF-8 JOBS_UPDATE_STREAM_LOG_FILE="${3:-}" JOBS_UPDATE_STREAM_OUTPUT_FILE="${4:-}" \
    /usr/bin/awk -v color="${1:-0}" -v lines="${2:-1}" '
    # URL 范围只在展示文本上识别；不会改写真实请求或输出数据。
    function urlInit() {
      urlPattern = "[A-Za-z][A-Za-z0-9+.-]*://[^[:space:]<>\"" sprintf("%c", 39) esc "]+"
      urlPunctuationCount = split("，|。|；|：|！|？|、|（|）|【|】|《|》|「|」|『|』|“|”|‘|’|｜", urlPunctuation, "\\|")
    }
    function urlCount(value, token, total, idx) {
      total = 0
      for (idx = 1; idx <= length(value); idx++) if (substr(value, idx, 1) == token) total++
      return total
    }
    function urlTrim(value, idx, at, last) {
      for (idx = 1; idx <= urlPunctuationCount; idx++) {
        at = index(value, urlPunctuation[idx])
        if (at) value = substr(value, 1, at - 1)
      }
      while (length(value)) {
        last = substr(value, length(value), 1)
        if (index(".,;:!?", last) > 0 || (last == ")" && urlCount(value, ")") > urlCount(value, "(")) ||
            (last == "]" && urlCount(value, "]") > urlCount(value, "[")) || (last == "}" && urlCount(value, "}") > urlCount(value, "{"))) {
          value = substr(value, 1, length(value) - 1)
        } else break
      }
      return value
    }
    function urlClean(value, preserve, output, token, start, size) {
      gsub(esc "\\][^" esc sprintf("%c", 7) "]*(" sprintf("%c", 7) "|" esc "\\\\)", "", value)
      output = ""
      while (match(value, esc "\\[[0-?]*[ -/]*[@-~]")) {
        start = RSTART; size = RLENGTH; token = substr(value, start, size)
        output = output substr(value, 1, start - 1)
        if (preserve && token ~ /m$/) output = output token
        value = substr(value, start + size)
      }
      return output value
    }
    # 保存原 SGR 的有效序列；RGB 中的零值不能误认为整体复位。
    function urlTrack(tokens, token, code, idx, total, reset, fields) {
      while (match(tokens, esc "\\[[0-9;:]*m")) {
        token = substr(tokens, RSTART, RLENGTH)
        tokens = substr(tokens, RSTART + RLENGTH)
        code = substr(token, 3, length(token) - 3); reset = (code == "")
        total = split(code, fields, ";")
        for (idx = 1; idx <= total; idx++) {
          if (fields[idx] == "0") reset = 1
          if ((fields[idx] == "38" || fields[idx] == "48" || fields[idx] == "58") && idx < total) {
            if (fields[idx + 1] == "2") idx += 4
            else if (fields[idx + 1] == "5") idx += 2
          }
        }
        if (reset) urlActive = ""
        urlActive = urlActive token
      }
    }
    # 按可见字符映射 SGR，下载出口链接用蓝下划线，其余链接用绿下划线。
    function urlRender(value, output, visible, rest, key, at, size, token, idx, offset, url, inURL) {
      value = urlClean(value, color)
      if (!color) return value
      for (key in urlStyles) delete urlStyles[key]
      for (key in urlStarts) delete urlStarts[key]
      for (key in urlEnds) delete urlEnds[key]
      visible = ""; rest = value
      while (match(rest, esc "\\[[0-9;:]*m")) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        visible = visible substr(rest, 1, at - 1)
        urlStyles[length(visible) + 1] = urlStyles[length(visible) + 1] token
        rest = substr(rest, at + size)
      }
      visible = visible rest; rest = visible; offset = 0
      while (match(rest, urlPattern)) {
        at = RSTART; size = RLENGTH; url = urlTrim(substr(rest, at, size))
        urlStarts[offset + at] = (substr(visible, 1, offset + at - 1) ~ /下载出口 [^[:space:]]+ · $/ ? "[34;4m" : "[32;4m")
        urlEnds[offset + at + length(url) - 1] = 1
        offset += at + length(url) - 1; rest = substr(visible, offset + 1)
      }
      output = ""; inURL = 0
      for (idx = 1; idx <= length(visible) + 1; idx++) {
        if (idx in urlStyles) {
          token = urlStyles[idx]; output = output token; urlTrack(token)
          if (inURL) output = output esc inURL
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { inURL = urlStarts[idx]; output = output esc inURL }
        output = output substr(visible, idx, 1)
        if (idx in urlEnds) { output = output esc "[0m" urlActive; inURL = 0 }
      }
      return output
    }
    BEGIN {
      esc = sprintf("%c", 27); first = 1; urlInit()
      logFile = ENVIRON["JOBS_UPDATE_STREAM_LOG_FILE"]
      outputFile = ENVIRON["JOBS_UPDATE_STREAM_OUTPUT_FILE"]
      if (logFile != "") { printf "%s", "" >> logFile; fflush(logFile) }
      if (outputFile != "") { printf "%s", "" >> outputFile; fflush(outputFile) }
    }
    {
      if (lines == 2) {
        if (!first) printf "%s\n", urlRender(pending)
        pending = $0; first = 0
      } else {
        if (!lines && !first) printf "\n"
        if (!color || logFile != "" || outputFile != "") clean = urlClean($0, 0)
        if (logFile != "") { print clean >> logFile; fflush(logFile) }
        if (outputFile != "") { print clean >> outputFile; fflush(outputFile) }
        printf "%s", (color ? urlRender($0) : clean)
        if (lines) printf "\n"
        fflush()
        first = 0
      }
    }
    END {
      if (lines == 2 && !first) {
        sub(sprintf("%c", 1) "$", "", pending)
        printf "%s", urlRender(pending)
      }
    }
  '
}

# 先保持日志与调用者数据为纯文本，只给当前终端显示 URL 样式。
jobs_deploy_display_stream() {
  local color=0
  if [ -t 1 ] && jobs_prompt_color_ready; then color=1; fi
  jobs_url_format "$color" 1
}
# JOBS_INPUT_CHOICE_STYLE_END

SCRIPT_PATH="${0:A}"
SCRIPT_DIR="${SCRIPT_PATH:h}"
PROJECT_DIR="${SCRIPT_DIR:h:h}"
CLOUDFLARE_DIR="${PROJECT_DIR}/部署/Cloudflare"
SCRIPT_BASENAME=""
LOG_FILE=""
MODE="interactive"
USE_COLOR=0
WRANGLER=""
ACCOUNT_ID=""
WORKER_NAME=""
DATABASE_NAME=""
CONFIG_FILE=""
HELPER=""
WHOAMI_FILE=""
UPLOAD_CONFIG=""
HEALTH_NETWORK="direct"
HEALTH_PROXY_URL=""
HEALTH_CURL_ARGS=()

# 根据终端能力渲染自述，日志始终不含颜色。
intro_line() {
  local role="$1"
  local message="$2"
  local style="0;34"
  [[ "$role" == title ]] && style="1;31"
  if [[ -t 1 && -n "${TERM:-}" && "${TERM:-}" != dumb && -z "${NO_COLOR+x}" ]]; then
    printf '\033[%sm%s\033[0m\n' "$style" "$message"
  else
    print -r -- "$message"
  fi
}
# 在任何业务操作前展示用途、范围和取消方式。
show_script_intro_and_wait() {
  SCRIPT_BASENAME="${SCRIPT_PATH:t:r}"
  LOG_FILE="${TMPDIR:-/tmp/}${SCRIPT_BASENAME}.log"
  intro_line title 'JobsDeviceInfo · 部署到 Cloudflare'
  intro_line body '1、检查依赖和部署配置，复用或创建专属 D1，构建网页与 Three.js 场景并测试后发布指定 Worker。'
  intro_line body '2、仅使用指定账户、Worker、D1；可选独立 custom_domain 由 Cloudflare 生成 DNS/TLS，不覆盖已有记录或原站点。'
  intro_line body '3、浏览器登录状态与命令行授权独立；缺少授权时由你在浏览器亲自确认。'
  intro_line body '4、发布后网站可公开访问；采集结果只供持有当前会话 Cookie 的浏览器查看。'
  intro_line body "日志：${LOG_FILE}"
  case "${1:-}" in
    --help|-h) show_help; exit 0 ;;
    --check) run_readonly_check; exit $? ;;
    --deploy) MODE="authorized" ;;
    '')
      if [[ ! -t 0 ]]; then
        print -u2 -- '✖ 当前没有可交互输入。请双击脚本，或在已审阅后明确使用 --deploy。'
        exit 1
      fi
      local reply=""
      IFS= read -r "reply?$(jobs_prompt_render '已了解范围：直接回车执行；任意字符后回车取消：')" || exit 1
      if [[ -n "$reply" ]]; then
        print -r -- '已取消，未执行业务。'
        exit 0
      fi
      ;;
    *) print -u2 -- "✖ 未知参数：$1"; show_help; exit 2 ;;
  esac
  if (( $# > 1 )); then
    print -u2 -- '✖ 不接受额外参数。'
    exit 2
  fi
}
# 输出可用参数，不触发安装或远程访问。
show_help() {
  print -r -- '用法：双击，或在项目根目录执行 zsh "./部署/MacOS/【MacOS】🚀部署到Cloudflare.command"'
  print -r -- '--help    显示说明。'
  print -r -- '--check   仅检查本地 Node/npm、模板和已安装依赖，不写日志、不联网。'
  print -r -- '--deploy  明确执行已审阅的部署；复用现有授权，无交互时不安装、不开启新 OAuth。'
  print -r -- '首次缺少依赖时会单独确认 npm ci；取消、失败或身份不匹配会停止。'
  print -r -- 'JOBS_DEVICE_HEALTH_NETWORK=direct|system-proxy 选择健康检查与安全域名绑定 API 的单条 curl 网络方式；默认 direct。'
}
# 只读检查已存在的环境，不初始化日志、不读认证凭据。
run_readonly_check() {
  local node_bin="$(command -v node 2>/dev/null)"
  [[ -z "$node_bin" && -x /opt/homebrew/bin/node ]] && node_bin=/opt/homebrew/bin/node
  [[ -z "$node_bin" && -x /usr/local/bin/node ]] && node_bin=/usr/local/bin/node
  if [[ -z "$node_bin" ]]; then
    print -u2 -- '✖ 缺少 Node.js 22.13 或更高版本：https://nodejs.org/'
    return 1
  fi
  "$node_bin" -e 'const [a,b]=process.versions.node.split(".").map(Number);if(a<22||(a===22&&b<13))process.exit(1);console.log("Node.js: "+process.version)' || return 1
  local npm_bin="$(command -v npm 2>/dev/null)"
  [[ -z "$npm_bin" && -x "${node_bin:h}/npm" ]] && npm_bin="${node_bin:h}/npm"
  [[ -n "$npm_bin" ]] || { print -u2 -- '✖ 缺少 npm，请修复 Node.js 官方安装。'; return 1; }
  NODE_DISABLE_COMPILE_CACHE=1 "$node_bin" "$npm_bin" --version || return 1
  "$node_bin" "${CLOUDFLARE_DIR}/deploy-config.mjs" check || return 1
  if "$node_bin" "${CLOUDFLARE_DIR}/deploy-config.mjs" check-deps 2>/dev/null; then
    print -r -- '✔ 直接依赖版本与 package.json 一致。'
  else
    print -r -- '⚠ 项目依赖尚未完整安装或版本不一致；正式执行时会询问 npm ci。'
  fi
  print -r -- '✔ 本地只读检查完成；尚未检查 Cloudflare 远程权限。'
}
# 初始化当前进程与项目内运行文件，保持系统配置不变。
initialize_runtime() {
  setopt NO_NOMATCH PIPE_FAIL
  export PATH="/opt/homebrew/bin:/usr/local/bin:${PATH}"
  export WRANGLER_SEND_METRICS=false
  export npm_config_color=false
  umask 077
  : > "$LOG_FILE" || exit 1
  HELPER="${CLOUDFLARE_DIR}/deploy-config.mjs"
  CONFIG_FILE="${PROJECT_DIR}/.deploy/wrangler.json"
  UPLOAD_CONFIG="${PROJECT_DIR}/.deploy/worker-upload.json"
  WRANGLER="${PROJECT_DIR}/node_modules/.bin/wrangler"
  cd "$PROJECT_DIR" || exit 1
}
# 显示简明状态并写入纯文本日志。
log() {
  local color=0
  if [[ -t 1 ]] && jobs_prompt_color_ready; then color=1; fi
  case "$1" in
    '✔ '*) printf '\033[1;32m%s\033[0m\n' "$1";;
    *) print -r -- "$1";;
  esac | jobs_url_format "$color" 1 "$LOG_FILE"
}
# 报告失败并停止，不继续执行后续远程业务。
die() {
  log "✖ $1"
  log "日志：${LOG_FILE}"
  exit 1
}
# 过滤颜色与可能出现在命令错误中的令牌内容。
sanitize_stream() {
  /usr/bin/perl -pe 's/\e\[[0-9;?]*[ -\/]*[\@-~]//g; s/((?:Bearer|oauth_token|api_token|access_token|refresh_token|CLOUDFLARE_API_TOKEN)[\s:="]+)[^\s",;]+/${1}[REDACTED]/ig; s#(https?://)[^/\s@]+:[^/\s@]+\@#${1}[REDACTED]\@#g; s#(/api/profile/)[A-Za-z0-9_-]+#${1}[REDACTED]#g'
}
# 执行单个明确步骤，并同步终端与日志及准确退出码。
run_step() {
  local label="$1"
  shift
  log "➤ ${label}"
  NO_COLOR=1 FORCE_COLOR=0 CLICOLOR=0 "$@" 2>&1 | sanitize_stream | tee -a "$LOG_FILE" | jobs_deploy_display_stream
  local codes=("${pipestatus[@]}")
  (( codes[1] == 0 && codes[2] == 0 && codes[3] == 0 && codes[4] == 0 )) || die "步骤失败：${label}"
  log "✔ ${label}完成"
}
# 仅在真实终端中确认当前必需的安装操作。
# 使用当前终端的行编辑，仅在有上一页时拦截左方向键。
# 退页后等当前按键队列安静，再显示上一页，避免旧回车确认新页面。
jobs_config_drain_input() {
    [[ -t 0 || -t 2 ]] || return 0
    local pending_key='' started=$SECONDS
    while IFS= read -r -s -k 1 -t 0.15 pending_key 2>/dev/null; do
        [[ "$pending_key" != $'\003' && "$pending_key" != $'\004' ]] || return 130
        (( SECONDS - started < 2 )) || return 130
    done
    return 0
}

# 终端的普通、应用光标和带修饰键的左方向键共用返回动作。
jobs_config_bind_left() {
    local keymap="$1" widget="$2" modifier
    bindkey -M "$keymap" $'\e[D' "$widget" &&
        bindkey -M "$keymap" $'\eOD' "$widget" &&
        bindkey -M "$keymap" $'\e\e[D' "$widget" &&
        bindkey -M "$keymap" $'\e\eOD' "$widget" || return 1
    for modifier in {2..8}; do
        bindkey -M "$keymap" $'\e[1;'"$modifier"D "$widget" || return 1
    done
}

jobs_config_back_widget() {
    config_went_back=1
    BUFFER=''
    zle accept-line
}
jobs_config_read() {
    local config_went_back=0 read_status=0 KEYTIMEOUT=30
    JOBS_CONFIG_ANSWER=''
    if [[ ! -t 0 ]]; then
        printf '%s' "$(jobs_prompt_render "$1")"
        IFS= read -r JOBS_CONFIG_ANSWER || return 130
        return 0
    fi
    local keymap="jobs-config-$$"
    bindkey -N "$keymap" emacs || return 2
    zle -N jobs-config-back jobs_config_back_widget
    if ! jobs_config_bind_left "$keymap" jobs-config-back; then
        bindkey -D "$keymap"
        zle -D jobs-config-back
        return 2
    fi
    printf '%s' "$(jobs_prompt_render "$1（← 回到上一页配置）")"
    vared -e -M "$keymap" -m "$keymap" JOBS_CONFIG_ANSWER || read_status=$?
    bindkey -D "$keymap"
    zle -D jobs-config-back
    if (( config_went_back )); then
        jobs_config_drain_input || return $?
        return 10
    fi
    (( read_status == 0 )) && [[ "$JOBS_CONFIG_ANSWER" != *$'\e'* ]] || return 130
}

confirm_install() {
  [[ -t 0 ]] || die '当前缺少必需依赖，非交互模式不执行安装。请双击脚本完成依赖确认。'
  log '来源：npm（按出口地区选源）（锁文件中的精确版本）；目标：项目根目录的 node_modules。'
  jobs_config_read '缺少本项目必需依赖：直接回车安装；任意字符后回车取消：' || return $?
  [[ -z "$JOBS_CONFIG_ANSWER" ]] || die '已取消依赖安装。'
}
# 仅解析公网出口地区，不输出或保存 IP。
jobs_download_region() {
  local trace code=0
  JOBS_ROUTE_REGION="${JOBS_DOWNLOAD_REGION:-}"
  if [ -z "$JOBS_ROUTE_REGION" ]; then
    trace="$(curl -q -fsS --proto '=https' --connect-timeout 2 --max-time 3 --max-filesize 4096 \
      https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null)" || code=$?
    [ "$code" -lt 128 ] || return "$code"
    if [ "$code" -eq 0 ]; then
      JOBS_ROUTE_REGION="$(printf '%s\n' "$trace" | LC_ALL=C awk '/^loc=/{n++; if ($0 ~ /^loc=[A-Z][A-Z]$/) c=substr($0,5)} END{if (n==1) print c}')"
    fi
  fi
  case "$JOBS_ROUTE_REGION" in
    CN|cn) JOBS_ROUTE_REGION=CN ;;
    XX|T1|'') JOBS_ROUTE_REGION=unknown ;;
    [A-Z][A-Z]|overseas|OVERSEAS) JOBS_ROUTE_REGION=overseas ;;
    *) JOBS_ROUTE_REGION=unknown ;;
  esac
}
# 只查询公网出口地区。包索引做小流量传输探测，失败不重放安装命令。
jobs_package_source() {
  local official="$1" mirror="$2" probe="$3" region
  local origin rate best=0 code
  JOBS_PACKAGE_SOURCE=''
  command -v curl >/dev/null 2>&1 || return 0
  jobs_download_region || return $?
  region="$JOBS_ROUTE_REGION"
  case "$region" in CN) set -- "$mirror" "$official" ;; *) set -- "$official" ;; esac
  for origin in "$@"; do
    code=0
    rate="$( { curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 2 --max-time 4 \
      --max-filesize 1048576 --speed-limit 32768 --speed-time 3 \
      --write-out '\n%{http_code} %{size_download} %{speed_download} %{time_starttransfer}\n' \
      "$origin/$probe" 2>/dev/null || printf '\nFAILED %s\n' "$?"; } | LC_ALL=C awk '
        /"name"[[:space:]]*:/ || /<a [^>]*href=.*(whl|tar\.gz)/ || /^v[0-9]+\.[0-9]+\.[0-9]+/ {valid=1}
        END{if ($1=="FAILED") exit $2; if (valid && $1==200 && $2>0 && $3>0) print int(($2<16384 && $4<1) ? 65536 : $3)}')" || code=$?
    [ "$code" -lt 128 ] || return "$code"
    [ "$code" -eq 0 ] || continue
    case "$rate" in ''|*[!0-9]*) continue ;; esac
    if [ "$rate" -gt "$best" ]; then best="$rate"; JOBS_PACKAGE_SOURCE="$origin"; fi
    if [ "$rate" -ge 32768 ]; then break; fi
  done
  if [ -n "$JOBS_PACKAGE_SOURCE" ] && [ -t 2 ] && jobs_prompt_color_ready; then
    printf '下载出口 %s · \033[34;4m%s\033[0m\n' "$region" "$JOBS_PACKAGE_SOURCE" >&2
  else
    printf '下载出口 %s · %s\n' "$region" "${JOBS_PACKAGE_SOURCE:-未取得有效样本，沿用原配置}" >&2
  fi
}
# 显式源、认证和离线设置留给包管理器处理。当前进程只传递已验证的公开源。
jobs_npm_source() {
  local package="$1" npm_cli="${2:-npm}" settings
  JOBS_PACKAGE_SOURCE=''
  [ -z "${npm_config_registry+x}${NPM_CONFIG_REGISTRY+x}${YARN_NPM_REGISTRY_SERVER+x}${COREPACK_NPM_REGISTRY+x}${NPM_TOKEN+x}${NODE_AUTH_TOKEN+x}" ] || return 0
  [ ! -f .yarnrc.yml ] && [ ! -f .yarnrc ] || return 0
  settings="$("$npm_cli" config list 2>/dev/null)" || return 0
  if printf '%s\n' "$settings" | LC_ALL=C grep -Ei '^[^;]*(registry|_auth|token|offline|proxy)[[:space:]]*=' >/dev/null; then return 0; fi
  jobs_package_source https://registry.npmjs.org https://registry.npmmirror.com "$package/latest"
}
jobs_npm_run() (
  local package="$1" npm_cli="${2:-npm}"
  shift
  case "$npm_cli" in sudo|*pnpm|*corepack|*npx) npm_cli=npm ;; esac
  jobs_npm_source "$package" "$npm_cli" || return $?
  if [ -n "$JOBS_PACKAGE_SOURCE" ]; then
    if [ "$1" = sudo ]; then "$@" --registry="$JOBS_PACKAGE_SOURCE/"; return $?; fi
    export npm_config_registry="$JOBS_PACKAGE_SOURCE/"
    case "$1" in *corepack) export COREPACK_NPM_REGISTRY="$JOBS_PACKAGE_SOURCE" ;; esac
  fi
  "$@"
)

# 自检 Node/npm 和项目依赖，只修复当前缺失的项目依赖。
check_environment() {
  command -v node >/dev/null 2>&1 || die '缺少 Node.js。请从 https://nodejs.org/ 安装 22.13+，再重新运行；不会自动修改 Homebrew。'
  node -e 'const [a,b]=process.versions.node.split(".").map(Number);if(a<22||(a===22&&b<13))process.exit(1)' || die '需要 Node.js 22.13 或更高版本：https://nodejs.org/'
  command -v npm >/dev/null 2>&1 || die '缺少 npm。请修复 Node.js 官方安装后重试。'
  node --version >> "$LOG_FILE" 2>&1 || die 'Node.js 不可用。'
  npm --version >> "$LOG_FILE" 2>&1 || die 'npm 不可用。'
  node "$HELPER" check || die '项目配置检查失败。'
  if ! node "$HELPER" check-deps >/dev/null 2>&1; then
    confirm_install || return $?
    run_step '安装锁定的项目依赖' jobs_npm_run wrangler npm ci --ignore-scripts
    node "$HELPER" check-deps >/dev/null 2>&1 || die '安装后依赖仍不完整，请检查 npm 日志。'
  fi
  [[ -x "$WRANGLER" ]] || die '项目内 Wrangler 入口缺失，请检查 node_modules。'
  run_step '验证项目内 Wrangler 可执行性' "$WRANGLER" --version
}
# 只读取当前已启用的系统 HTTPS 代理，不采集无关键或修改系统状态。
read_system_https_proxy() {
  local proxy_state="$(/usr/sbin/scutil --proxy 2>/dev/null)" || return 1
  local enabled="$(print -r -- "$proxy_state" | /usr/bin/awk '$1 == "HTTPSEnable" {print $3; exit}')"
  local proxy_host="$(print -r -- "$proxy_state" | /usr/bin/awk '$1 == "HTTPSProxy" {print $3; exit}')"
  local proxy_port="$(print -r -- "$proxy_state" | /usr/bin/awk '$1 == "HTTPSPort" {print $3; exit}')"
  [[ "$enabled" == 1 && -n "$proxy_host" && -n "$proxy_port" ]] || return 1
  local host_pattern='^([A-Za-z0-9.-]+|[a-fA-F0-9:]+|\[[a-fA-F0-9:]+\])$'
  local port_pattern='^[0-9]{1,5}$'
  [[ "$proxy_host" =~ "$host_pattern" && "$proxy_port" =~ "$port_pattern" ]] || return 1
  (( 10#$proxy_port >= 1 && 10#$proxy_port <= 65535 )) || return 1
  if [[ "$proxy_host" == *:* && "$proxy_host" != \[*\] ]]; then
    proxy_host="[${proxy_host}]"
  fi
  print -r -- "http://${proxy_host}:${proxy_port}"
}
# 明确当前 curl 请求的网络范围和恢复方式，不持久化代理。

# 返回、取消、失败和正常选择使用不同结果，防止候选进入后续部署。
select_config_option() {
  local entries="$1" prompt="$2" header="$3" reply selector_status=0
  reply="$(print -r -- "$entries" | FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' fzf --expect=left,shift-left,alt-left,ctrl-left,alt-shift-left,ctrl-alt-left,ctrl-shift-left,ctrl-alt-shift-left --delimiter=$'\t' --with-nth=2 --bind='up:up,down:down,esc:abort,ctrl-c:abort' --prompt="$prompt > " --header="$header；← 回到上一页配置")" || selector_status=$?
  local pressed_key="${reply%%$'\n'*}"
  if [[ ( "$pressed_key" == left || "$pressed_key" == *-left ) && ( "$selector_status" == 0 || "$selector_status" == 1 ) ]]; then
    jobs_config_drain_input || return $?
    return 10
  fi
  if [[ "$selector_status" == 130 || "$selector_status" == 1 ]]; then return 130; fi
  (( selector_status == 0 )) || return "$selector_status"
  reply="${reply#$'\n'}"
  [[ -n "$reply" ]] || return 130
  print -r -- "${reply%%$'\t'*}"
}

configure_health_network() {
  HEALTH_NETWORK="${JOBS_DEVICE_HEALTH_NETWORK:-direct}"
  NETWORK_PAGE_SHOWN=0
  if [[ -z "${JOBS_DEVICE_HEALTH_NETWORK+x}" && "$MODE" == interactive ]]; then
    local available_proxy="$(read_system_https_proxy)"
    if [[ -n "$available_proxy" ]]; then
      command -v fzf >/dev/null 2>&1 || die '选择网络方式需要 fzf；请安装 fzf，或明确设置 JOBS_DEVICE_HEALTH_NETWORK=direct 后重试。'
      fzf --version >/dev/null 2>&1 || die 'fzf 无法执行，停止网络方式选择。'
      NETWORK_PAGE_SHOWN=1
      HEALTH_NETWORK="$(select_config_option $'direct\t直连（默认，不使用本次显式代理）\nsystem-proxy\t使用当前系统 HTTPS 代理' '部署检查网络' '仅健康检查与独立域名绑定 API；回车确认，Esc 取消')" || return $?
    fi
  fi
  case "$HEALTH_NETWORK" in
    direct)
      HEALTH_CURL_ARGS=(--proxy '' --noproxy '*')
      log 'ℹ 健康检查与安全域名 API 使用直连：不注入本次显式代理，底层系统路由保持原样。'
      ;;
    system-proxy)
      HEALTH_PROXY_URL="$(read_system_https_proxy)" || die '系统未启用有效静态 HTTPS 代理；不会猜测端口、启用代理或静默改选其它线路。'
      HEALTH_CURL_ARGS=(--proxy "$HEALTH_PROXY_URL" --noproxy '')
      log '⚠ 将沿用当前系统代理改变本次请求路径：仅健康检查和安全域名绑定 API 的 curl 子进程，连接可能因代理失效而失败。'
      log "代理地址：${HEALTH_PROXY_URL}（不接受或记录代理凭据）"
      log '恢复：单条 curl 结束即停止使用；不修改系统、用户或全局环境。后续选择 direct 即不注入本次代理。'
      ;;
    *) die 'JOBS_DEVICE_HEALTH_NETWORK 仅支持 direct 或 system-proxy。' ;;
  esac
}
# 取得当前已有的 Cloudflare 授权，首次授权由用户操作浏览器。
check_cloudflare_auth() {
  mkdir -p "${PROJECT_DIR}/.deploy" || die '无法创建项目部署配置目录。'
  WHOAMI_FILE="${PROJECT_DIR}/.deploy/whoami.json"
  if ! "$WRANGLER" whoami --json > "$WHOAMI_FILE" 2> "${PROJECT_DIR}/.deploy/auth-error.log"; then
    [[ -t 0 ]] || die '命令行尚未登录 Cloudflare。请双击部署脚本，在浏览器亲自完成 Wrangler 授权。'
    log '⚠ Wrangler 尚未登录；将打开 Cloudflare 官方授权页，需要你亲自审阅并确认。'
    jobs_config_read '直接回车打开登录；任意字符后回车取消：' || return $?
    [[ -z "$JOBS_CONFIG_ANSWER" ]] || die '已取消登录。'
    run_step '打开 Cloudflare Wrangler 登录' "$WRANGLER" login
    "$WRANGLER" whoami --json > "$WHOAMI_FILE" 2> "${PROJECT_DIR}/.deploy/auth-error.log" || die '登录后仍无法读取账户信息。'
  fi
  local settings_line="$(node "$HELPER" settings)" || die '无法解析 部署/Cloudflare/deploy.settings.json。'
  ACCOUNT_ID="${settings_line%%$'\t'*}"
  local remainder="${settings_line#*$'\t'}"
  WORKER_NAME="${remainder%%$'\t'*}"
  DATABASE_NAME="${remainder#*$'\t'}"
  ACCOUNT_PAGE_SHOWN=0
  if [[ -z "$ACCOUNT_ID" ]]; then
    ACCOUNT_PAGE_SHOWN=1
    select_account || return $?
  fi
  node "$HELPER" assert-account "$ACCOUNT_ID" < "$WHOAMI_FILE" || die '当前授权与部署账户不匹配。'
  node "$HELPER" config '00000000-0000-0000-0000-000000000000' "$ACCOUNT_ID" || die '无法生成部署配置。'
  log "✔ 目标账户：${ACCOUNT_ID}；Worker：${WORKER_NAME}；D1：${DATABASE_NAME}"
}
# 无预置账户时使用 fzf 精确选择，不回退为隐式首项。
select_account() {
  [[ -t 0 ]] || die '配置未填写 account_id，非交互模式无法选择账户。'
  command -v fzf >/dev/null 2>&1 || die '需要 fzf 选择账户。请安装 fzf，或在 部署/Cloudflare/deploy.settings.json 填入 account_id。'
  fzf --version >/dev/null 2>&1 || die 'fzf 无法正常运行，请修复后重试。'
  local entries="$(node "$HELPER" accounts < "$WHOAMI_FILE")" || die '无法读取账户列表。'
  [[ -n "$entries" ]] || die '当前授权未返回可选账户。'
  ACCOUNT_ID="$(select_config_option "$entries" 'Cloudflare 账户' '回车确认；Esc 取消部署')" || return $?
}
# 首次接管同名 Worker 时要求显式确认，已有本项目记录可直接更新。
check_worker_ownership() {
  if node "$HELPER" owns-worker >/dev/null 2>&1; then
    return 0
  fi
  local listing="${PROJECT_DIR}/.deploy/existing-deployments.log"
  if "$WRANGLER" deployments list --name "$WORKER_NAME" --config "$CONFIG_FILE" > "$listing" 2>&1; then
    [[ -t 0 ]] || die '远端已存在同名 Worker，但项目根目录没有匹配部署记录；请在终端核对后确认接管，避免覆盖其它项目。'
    log "⚠ 远端已存在 ${WORKER_NAME}，项目根目录尚无匹配部署记录。"
    jobs_config_read '确认这是本项目并允许更新，请输入全大写 YES（区分大小写）；其它输入取消：' || return $?
    [[ "$JOBS_CONFIG_ANSWER" == YES ]] || die '未确认接管同名 Worker，停止部署。'
  elif ! /usr/bin/grep -Eq '10007|not found|does not exist|could not be found' "$listing"; then
    sanitize_stream < "$listing" | tee -a "$LOG_FILE" | jobs_deploy_display_stream
    die '无法确认 Worker 是否存在，请检查权限和网络后重试。'
  fi
  node "$HELPER" mark-pending || die '无法保存本项目的待完成部署归属记录。'
}
# 精确查找本项目数据库；缺少时只创建指定名称，不操作其它数据库。
prepare_database() {
  local list_file="${PROJECT_DIR}/.deploy/databases.json"
  "$WRANGLER" d1 list --json --config "$CONFIG_FILE" > "$list_file" 2> "${PROJECT_DIR}/.deploy/database-error.log" || die '无法查询 D1 数据库。'
  local database_id="$(node "$HELPER" database-id < "$list_file")" || die '无法解析 D1 数据库列表。'
  if [[ -z "$database_id" ]]; then
    log "来源：https://api.cloudflare.com/；目标：账户 ${ACCOUNT_ID} 下的独立 D1 ${DATABASE_NAME}。"
    run_step '创建本项目专属 D1 数据库' "$WRANGLER" d1 create "$DATABASE_NAME" --config "$CONFIG_FILE" --location apac --update-config=false
    "$WRANGLER" d1 list --json --config "$CONFIG_FILE" > "$list_file" 2> "${PROJECT_DIR}/.deploy/database-error.log" || die '建库后无法重新读取 D1。'
    database_id="$(node "$HELPER" database-id < "$list_file")" || die '建库后无法解析 D1 列表。'
    [[ -n "$database_id" ]] || die '建库后未发现指定数据库，停止发布。'
  fi
  node "$HELPER" config "$database_id" "$ACCOUNT_ID" || die '写入专属数据库配置失败。'
  log "✔ 复用目标 D1：${DATABASE_NAME}（${database_id}）"
}
# 在发布前验证源码，迁移只作用于当前绑定的专属数据库。
validate_and_migrate() {
  run_step '构建网页、二维码与 Three.js 场景' npm run build:assets
  run_step '运行项目测试' npm test
  run_step '检查 Worker 构建产物' "$WRANGLER" deploy --dry-run --config "$CONFIG_FILE" --outdir "${PROJECT_DIR}/.build"
  run_step '应用专属 D1 数据库迁移' "$WRANGLER" d1 migrations apply DB --remote --config "$CONFIG_FILE"
}
# 发布指定 Worker，健康检查成功后才记录地址并打开页面。
deploy_and_verify() {
  local deployment_log="${PROJECT_DIR}/.deploy/deployment.log"
  log "来源：${PROJECT_DIR}/代码/项目代码/后端/Worker 与 ${PROJECT_DIR}/.web-build；目标：Cloudflare Workers / ${WORKER_NAME}。"
  node "$HELPER" upload-config || die '无法生成禁止自动域名覆盖的 Worker 上传配置。'
  NO_COLOR=1 FORCE_COLOR=0 CLICOLOR=0 "$WRANGLER" deploy --config "$UPLOAD_CONFIG" 2>&1 | sanitize_stream | tee "$deployment_log" | tee -a "$LOG_FILE" | jobs_deploy_display_stream
  local codes=("${pipestatus[@]}")
  (( codes[1] == 0 && codes[2] == 0 && codes[3] == 0 && codes[4] == 0 && codes[5] == 0 )) || die 'Worker 发布失败。'
  node "$HELPER" bind-domain "$HEALTH_PROXY_URL" 2>&1 | sanitize_stream | tee -a "$deployment_log" | tee -a "$LOG_FILE" | jobs_deploy_display_stream
  local binding_codes=("${pipestatus[@]}")
  (( binding_codes[1] == 0 && binding_codes[2] == 0 && binding_codes[3] == 0 && binding_codes[4] == 0 && binding_codes[5] == 0 )) || die '独立域名绑定失败；未尝试覆盖已有记录。'
  local deployed_url="$(node "$HELPER" url < "$deployment_log")" || die '发布成功，但无法解析访问地址，请查看 Cloudflare 控制台。'
  local health_file="${PROJECT_DIR}/.deploy/health.json"
  local attempt=1
  local healthy=0
  while (( attempt <= 6 )); do
    if /usr/bin/curl "${HEALTH_CURL_ARGS[@]}" --fail --silent --show-error --connect-timeout 8 --max-time 15 "${deployed_url}/api/health" > "$health_file" 2>/dev/null && node -e 'const x=JSON.parse(require("node:fs").readFileSync(process.argv[1],"utf8"));if(x.ok!==true||x.service!=="JobsDeviceInfo")process.exit(1)' "$health_file"; then
      healthy=1
      break
    fi
    log "⚠ 等待 Worker 生效，健康检查 ${attempt}/6 尚未通过。"
    (( attempt++ ))
    /bin/sleep 2
  done
  (( healthy == 1 )) || die "已发布但健康检查未通过：${deployed_url}；不会写入成功部署记录。"
  local direct_without_proxy="true"
  if [[ "$HEALTH_NETWORK" == system-proxy ]]; then
    local direct_health_file="${PROJECT_DIR}/.deploy/health-direct.json"
    direct_without_proxy="false"
    if /usr/bin/curl --proxy '' --noproxy '*' --fail --silent --show-error --connect-timeout 3 --max-time 6 "${deployed_url}/api/health" > "$direct_health_file" 2>/dev/null && node -e 'const x=JSON.parse(require("node:fs").readFileSync(process.argv[1],"utf8"));if(x.ok!==true||x.service!=="JobsDeviceInfo")process.exit(1)' "$direct_health_file"; then
      direct_without_proxy="true"
    fi
  fi
  node "$HELPER" save-deployment "$deployed_url" "$HEALTH_NETWORK" "$direct_without_proxy" || die '选定线路检查已通过，但部署记录保存失败。'
  log "✔ Cloudflare 发布完成；选定线路（${HEALTH_NETWORK}）检查成功：${deployed_url}"
  if [[ "$direct_without_proxy" == true ]]; then
    log '✔ 本机不注入显式代理访问成功；此结果仅代表本机，尚未验证手机 4G 或其它网络。'
  else
    log '⚠ 本机不注入显式代理访问失败；代理线路成功不能视为手机 4G 可用。'
  fi
  log '手机网络与真实采集尚待单独验收；部署记录已明确标记 mobileVerified=false。'
  log 'iPhone 请使用 Safari 打开此地址，确认描述文件后回到网页查看；IMEI 不保证系统回传。'
  log "日志：${LOG_FILE}"
  if [[ "${JOBS_DEVICE_NO_OPEN:-0}" != 1 ]]; then
    /usr/bin/open "$deployed_url" || log '⚠ 未能自动打开浏览器，请复制上方地址。'
  fi
}
# 编排说明、验证和部署，保持入口只有高层职责调用。
main() {
  show_script_intro_and_wait "$@" # 展示固定自述并处理只读入口和执行确认。
  initialize_runtime # 确认后才初始化当前进程、日志与路径。
  local page=environment decision network_page=0 account_page=0
  local NETWORK_PAGE_SHOWN=0 ACCOUNT_PAGE_SHOWN=0
  while true; do
    decision=0
    case "$page" in
      introduction)
        show_script_intro_and_wait "$@"
        page=environment
        ;;
      environment)
        check_environment || decision=$?
        case "$decision" in
          10) page=introduction ;;
          0) page=network ;;
          *) return "$decision" ;;
        esac
        ;;
      network)
        configure_health_network || decision=$?
        network_page="$NETWORK_PAGE_SHOWN"
        case "$decision" in
          10) page=introduction ;;
          0) page=account ;;
          *) return "$decision" ;;
        esac
        ;;
      account)
        check_cloudflare_auth || decision=$?
        account_page="$ACCOUNT_PAGE_SHOWN"
        case "$decision" in
          10) if (( network_page )); then page=network; else page=introduction; fi ;;
          0) page=ownership ;;
          *) return "$decision" ;;
        esac
        ;;
      ownership)
        check_worker_ownership || decision=$?
        case "$decision" in
          10)
            if (( account_page )); then page=account
            elif (( network_page )); then page=network
            else page=introduction
            fi
            ;;
          0) break ;;
          *) return "$decision" ;;
        esac
        ;;
    esac
  done
  prepare_database # 精确复用或创建本项目数据库。
  validate_and_migrate # 通过测试与构建后应用专属数据库迁移。
  deploy_and_verify # 发布并验证线上健康状态。
}

main "$@"
