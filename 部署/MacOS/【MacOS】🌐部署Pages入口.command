#!/bin/zsh
# 脚本自述：
# - 脚本名称：【MacOS】🌐部署Pages入口.command
# - 核心用途：更新已存在的专属 Cloudflare Pages 薄入口，并验证绑定的采集 Worker 健康状态。
# - 影响范围：仅本项目网页和 Pages 构建、指定 Pages 项目和已验证访问地址；不发布 Worker、不迁移 D1。
# - 运行提示：双击后按回车执行，其他输入重新等待；--deploy 需已有匹配归属记录，不自动安装、登录或建项目。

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
    # 用可见字符位置映射原 SGR，URL 内已有样式也会重新覆为绿下划线。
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
        urlStarts[offset + at] = 1; urlEnds[offset + at + length(url) - 1] = 1
        offset += at + length(url) - 1; rest = substr(visible, offset + 1)
      }
      output = ""; inURL = 0
      for (idx = 1; idx <= length(visible) + 1; idx++) {
        if (idx in urlStyles) {
          token = urlStyles[idx]; output = output token; urlTrack(token)
          if (inURL) output = output esc "[32;4m"
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { output = output esc "[32;4m"; inURL = 1 }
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
PAGES_DIR=""
CONFIG_FILE=""
NODE_BIN=""
WRANGLER=""
ACCOUNT_ID=""
PAGES_PROJECT=""
WORKER_SERVICE=""
PUBLIC_URL=""
MODE="interactive"
LOG_FILE=""
RUNTIME_DIR=""
HEALTH_NETWORK="direct"
HEALTH_PROXY_URL=""
HEALTH_CURL_ARGS=()
DIRECT_HEALTHY=0
SELECTED_HEALTHY=0

# 按真实终端能力显示自述，纯文本环境不输出颜色。
intro_line() {
  local role="$1"
  local text="$2"
  local style="0;32"
  [[ "$role" == title ]] && style="1;32"
  if [[ -t 1 && -n "${TERM:-}" && "${TERM:-}" != dumb && -z "${NO_COLOR+x}" ]]; then
    printf '\033[%sm%s\033[0m\n' "$style" "$text"
  else
    print -r -- "$text"
  fi
}
# 在安装、文件写入或远程操作前展示固定说明与执行确认。
show_script_intro_and_wait() {
  SCRIPT_BASENAME="${SCRIPT_PATH:t:r}"
  PAGES_DIR="${CLOUDFLARE_DIR}/Pages"
  CONFIG_FILE="${PAGES_DIR}/wrangler.json"
  WRANGLER="${PROJECT_DIR}/node_modules/.bin/wrangler"
  intro_line title 'JobsDeviceInfo · 部署 Pages 入口'
  intro_line body '1、仅更新已存在的专属 Pages 入口；先有采集 Worker 后端，本入口不发布 Worker 或迁移数据库。'
  intro_line body '2、从 部署/Cloudflare/Pages/wrangler.json 与部署/Cloudflare/deploy.settings.json核对账户、Pages 项目和 DEVICE_SERVICE，复用现有 Wrangler 授权。'
  intro_line body '3、不安装依赖、不升级、不登录、不创建项目；非交互发布必须已有同账户、项目、服务及完整目录的归属记录。'
  intro_line body '4、健康检查默认不使用显式代理；可仅对检查请求沿用当前系统 HTTPS 代理，并额外报告直连结果。'
  intro_line body '5、验证通过后更新 Pages 部署记录、部署/Cloudflare/public-site.json 和部署/MacOS 内线上快捷方式；不改原 Worker 部署记录。'
  intro_line body '日志：确认后在系统临时目录新建独立 JobsDevicePages 目录，并显示实际位置。'
  if (( $# > 1 )); then
    print -u2 -- '✖ 仅接受一个入口参数。'
    exit 2
  fi
  case "${1:-}" in
    --help|-h) show_help; exit 0 ;;
    --check) run_readonly_check; exit $? ;;
    --deploy) MODE="authorized" ;;
    '')
      [[ -t 0 ]] || { print -u2 -- '✖ 当前没有交互输入；请双击脚本，或审阅后使用 --deploy。'; exit 1; }
      local intro_input
      while true; do
        jobs_prompt_output printf '%s' '按回车继续，Ctrl+C 取消。'
        IFS= read -r intro_input || exit 130
        [[ -z "$intro_input" ]] && break
      done
      ;;
    *) print -u2 -- "✖ 未知参数：$1"; show_help; exit 2 ;;
  esac
}
# 显示参数与进程内网络开关，不启动检查或写入。
show_help() {
  print -r -- '用法：双击，或在项目根目录执行 zsh "./部署/MacOS/【MacOS】🌐部署Pages入口.command"'
  print -r -- '--help    本地说明，不写日志、不联网。'
  print -r -- '--check   本地配置、依赖、归属记录检查，不写日志、不联网。'
  print -r -- '--deploy  发布已存在的已确认专属 Pages 项目；非交互模式要求匹配归属记录。'
  print -r -- 'JOBS_DEVICE_HEALTH_NETWORK=direct|system-proxy：仅健康检查 curl 使用，默认 direct。'
  print -r -- 'JOBS_DEVICE_NO_OPEN=1：跳过成功后的浏览器打开。'
  print -r -- '脚本不自动创建项目或授权，不改项目根目录的 .deployment.json 与部署/Cloudflare/deploy.settings.json。'
}
# 只读检查所需 Node/npm 与精确版本依赖，不调用安装或认证。
check_local_dependencies() {
  NODE_BIN="$(command -v node 2>/dev/null)"
  [[ -z "$NODE_BIN" && -x /opt/homebrew/bin/node ]] && NODE_BIN=/opt/homebrew/bin/node
  [[ -z "$NODE_BIN" && -x /usr/local/bin/node ]] && NODE_BIN=/usr/local/bin/node
  [[ -n "$NODE_BIN" ]] || { print -u2 -- '✖ 请先安装 Node.js 22.13+：https://nodejs.org/'; return 1; }
  NODE_DISABLE_COMPILE_CACHE=1 "$NODE_BIN" -e 'const [a,b]=process.versions.node.split(".").map(Number);if(a<22||(a===22&&b<13))process.exit(1);console.log("Node.js: "+process.version)' || return 1
  local npm_bin="$(command -v npm 2>/dev/null)"
  [[ -z "$npm_bin" && -x "${NODE_BIN:h}/npm" ]] && npm_bin="${NODE_BIN:h}/npm"
  [[ -n "$npm_bin" ]] || { print -u2 -- '✖ 缺少 npm，请先修复 Node.js 官方安装。'; return 1; }
  NODE_DISABLE_COMPILE_CACHE=1 "$NODE_BIN" "$npm_bin" --version || return 1
  NODE_DISABLE_COMPILE_CACHE=1 "$NODE_BIN" --input-type=module - "$PROJECT_DIR" <<'NODE'
import fs from 'node:fs';
import path from 'node:path';
const root = process.argv[2];
try {
  const pkg = JSON.parse(fs.readFileSync(path.join(root, 'package.json'), 'utf8'));
  for (const [name, version] of Object.entries({ ...pkg.dependencies, ...pkg.devDependencies })) {
    const installed = JSON.parse(fs.readFileSync(path.join(root, 'node_modules', name, 'package.json'), 'utf8'));
    if (installed.version !== version) throw new Error(`依赖 ${name} 不完整或版本不一致。`);
  }
  for (const name of ['部署/Cloudflare/Pages/worker.js', '部署/Cloudflare/Pages/wrangler.json', '部署/Cloudflare/public-site.json', '部署/Cloudflare/Pages/build-pages.mjs', '工具/build-assets.mjs']) {
    const info = fs.lstatSync(path.join(root, name));
    if (!info.isFile() || info.isSymbolicLink() || info.nlink !== 1) throw new Error(`必须是项目内独立普通文件：${name}`);
  }
  console.log('✔ 本地直接依赖与 Pages 源文件检查通过；未执行安装。');
} catch (error) {
  console.error(`✖ ${error.message} 请先完成原项目依赖准备，再运行本入口。`);
  process.exitCode = 1;
}
NODE
}
# 从 Pages 专用配置与部署设置核对唯一的实际部署目标。
load_target_config() {
  local target_line=""
  target_line="$(NODE_DISABLE_COMPILE_CACHE=1 "$NODE_BIN" --input-type=module - "$PROJECT_DIR" <<'NODE'
import fs from 'node:fs';
import path from 'node:path';
const root = process.argv[2];
try {
  const configDir = path.join(root, '部署', 'Cloudflare');
  const pagesDir = path.join(configDir, 'Pages');
  const settings = JSON.parse(fs.readFileSync(path.join(configDir, 'deploy.settings.json'), 'utf8'));
  const config = JSON.parse(fs.readFileSync(path.join(pagesDir, 'wrangler.json'), 'utf8'));
  const services = (config.services || []).filter((entry) => entry.binding === 'DEVICE_SERVICE');
  if (!/^[a-f0-9]{32}$/i.test(settings.account_id || '')) throw new Error('部署设置缺少有效 account_id。');
  if (!/^[a-z0-9][a-z0-9-]{0,62}$/.test(config.name || '')) throw new Error('Pages 项目名无效。');
  if (services.length !== 1 || services[0].service !== settings.worker_name || !/^[a-z0-9][a-z0-9-]{0,62}$/.test(settings.worker_name || '')) throw new Error('DEVICE_SERVICE 与部署设置的 Worker 不一致。');
  if (config.account_id) throw new Error('Pages 配置不接受 account_id，请使用部署设置。');
  if (path.resolve(pagesDir, config.pages_build_output_dir || '') !== path.join(root, '.pages-build')) throw new Error('Pages 输出目录必须精确为本项目 .pages-build。');
  console.log([settings.account_id, config.name, services[0].service].join('\t'));
} catch (error) {
  console.error(`✖ ${error.message}`);
  process.exitCode = 1;
}
NODE
)" || return 1
  ACCOUNT_ID="${target_line%%$'\t'*}"
  local remaining="${target_line#*$'\t'}"
  PAGES_PROJECT="${remaining%%$'\t'*}"
  WORKER_SERVICE="${remaining#*$'\t'}"
  PUBLIC_URL="https://${PAGES_PROJECT}.pages.dev"
  print -r -- "目标账户：${ACCOUNT_ID}；Pages：${PAGES_PROJECT}；后端：${WORKER_SERVICE}"
}
# 仅凭匹配账户、项目、服务和项目真实路径确认已有部署归属。
owner_record_matches() {
  NODE_DISABLE_COMPILE_CACHE=1 "$NODE_BIN" --input-type=module - "$PROJECT_DIR" "$ACCOUNT_ID" "$PAGES_PROJECT" "$WORKER_SERVICE" <<'NODE'
import fs from 'node:fs';
import path from 'node:path';
const [root, account, project, worker] = process.argv.slice(2);
try {
  const file = path.join(root, '.pages-deployment.json');
  const info = fs.lstatSync(file);
  if (!info.isFile() || info.isSymbolicLink() || info.nlink !== 1) process.exit(1);
  const record = JSON.parse(fs.readFileSync(file, 'utf8'));
  if (record.account_id !== account || record.pages_project !== project || record.worker !== worker || record.project_dir !== fs.realpathSync(root)) process.exit(1);
} catch {
  process.exitCode = 1;
}
NODE
}
# 执行完全本地的配置、依赖和归属检查，缺记录仅提示不发布。
run_readonly_check() {
  check_local_dependencies || return 1
  load_target_config || return 1
  if owner_record_matches; then
    print -r -- '✔ Pages 部署归属记录与当前目标及目录一致。'
  else
    print -r -- '⚠ 尚无匹配 Pages 部署归属记录；非交互发布会停止，交互接管须核对后输入 YES。'
  fi
  print -r -- '✔ 本地只读检查完成；未检查远端项目、授权或实际可达性。'
}
# 确认后创建私有运行目录并初始化纯文本日志，不更改代理。
initialize_runtime() {
  setopt NO_NOMATCH PIPE_FAIL
  export PATH="/opt/homebrew/bin:/usr/local/bin:${PATH}"
  export WRANGLER_SEND_METRICS=false
  umask 077
  local temp_parent="${TMPDIR:-/tmp}"
  RUNTIME_DIR="$(/usr/bin/mktemp -d "${temp_parent%/}/JobsDevicePages.XXXXXXXX")" || { print -u2 -- '✖ 无法创建独立临时目录。'; exit 1; }
  LOG_FILE="${RUNTIME_DIR}/${SCRIPT_BASENAME}.log"
  : > "$LOG_FILE" || exit 1
  trap cleanup_health_files EXIT
  cd "$PROJECT_DIR" || exit 1
  log "日志：${LOG_FILE}"
}
# 删除本脚本自己生成的健康响应临时文件，保留脱敏日志。
cleanup_health_files() {
  if [[ -n "$RUNTIME_DIR" && -d "$RUNTIME_DIR" && ! -L "$RUNTIME_DIR" ]]; then
    /bin/rm -f -- "${RUNTIME_DIR}/health-selected.json" "${RUNTIME_DIR}/health-direct.json"
  fi
}
# 同步输出简明状态并保留纯文本日志。
log() {
  local color=0
  if [[ -t 1 ]] && jobs_prompt_color_ready; then color=1; fi
  case "$1" in
    '✔ '*) printf '\033[1;32m%s\033[0m\n' "$1";;
    *) print -r -- "$1";;
  esac | jobs_url_format "$color" 1 "$LOG_FILE"
}
# 报告失败并停止，保留先前成功的部署记录。
die() {
  log "✖ $1"
  log "日志：${LOG_FILE}"
  exit 1
}
# 移除终端颜色、认证字段和 URL 中的随机采集凭据。
sanitize_stream() {
  /usr/bin/perl -pe 's/\e\[[0-9;?]*[ -\/]*[\@-~]//g; s/((?:Bearer|oauth_token|api_token|access_token|refresh_token|CLOUDFLARE_API_TOKEN)[\s:="]+)[^\s",;]+/${1}[REDACTED]/ig; s/\b(Authorization|Set-Cookie|Cookie):[^\r\n]*/${1}: [REDACTED]/ig; s#(https?://)[^/\s@]+:[^/\s@]+\@#${1}[REDACTED]\@#g; s#(/api/profile/)[A-Za-z0-9_-]+#${1}[REDACTED]#g; s#([\#?&](?:pair|token|challenge)=)[^&\s]+#${1}[REDACTED]#ig'
}
# 执行单个构建或发布步骤，并核对整个日志管道的退出状态。
run_logged() {
  local label="$1"
  shift
  log "➤ ${label}"
  NO_COLOR=1 FORCE_COLOR=0 CLICOLOR=0 "$@" 2>&1 | sanitize_stream | tee -a "$LOG_FILE" | jobs_deploy_display_stream
  local results=("${pipestatus[@]}")
  (( results[1] == 0 && results[2] == 0 && results[3] == 0 && results[4] == 0 )) || die "步骤失败：${label}"
  log "✔ ${label}完成"
}
# 在正式运行中检查健康依赖，不执行安装、升级或登录。
check_environment() {
  check_local_dependencies || die '本地依赖不可用，未进行任何远程发布。'
  load_target_config || die 'Pages 专用配置检查失败。'
  [[ -x "$WRANGLER" ]] || die '项目内 Wrangler 入口不可执行，请先修复项目依赖。'
}
# 发布前核对归属；缺少记录时仅允许终端精确确认采纳。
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

confirm_project_ownership() {
  if owner_record_matches; then
    log '✔ Pages 项目与账户、Worker 服务及项目完整目录匹配。'
    return 0
  fi
  [[ -t 0 ]] || die '缺少匹配的 .pages-deployment.json，非交互模式不发布；请先在终端审阅目标并确认归属。'
  log "⚠ 现有 Pages 归属记录未匹配。待更新：${ACCOUNT_ID} / ${PAGES_PROJECT}；后端：${WORKER_SERVICE}。"
  jobs_config_read '确认这是本项目专属 Pages 入口，请输入全大写 YES（区分大小写）；其它输入取消：' || return $?
  [[ "$JOBS_CONFIG_ANSWER" == YES ]] || die '未确认 Pages 项目归属，不发布。'
}
# 每条 Wrangler 命令只在其进程内明确账户和 Pages 工作目录。
wrangler_pages() {
  WRANGLER_ACCOUNT_ID="$ACCOUNT_ID" "$WRANGLER" --cwd "$PAGES_DIR" "$@"
}
# 复用现有授权并精确核对远端项目存在，不创建项目或新授权。
check_remote_target() {
  local auth_json=""
  auth_json="$(wrangler_pages whoami --json 2> >(sanitize_stream >> "$LOG_FILE"))" || die 'Wrangler 未登录或现有授权不可用；请先自行完成原项目授权，本入口不登录。'
  print -r -- "$auth_json" | NODE_DISABLE_COMPILE_CACHE=1 "$NODE_BIN" -e 'try{const v=JSON.parse(require("node:fs").readFileSync(0,"utf8"));if(!(v.accounts||v.user?.accounts||[]).some(x=>x.id===process.argv[1]))process.exit(1)}catch{process.exit(1)}' "$ACCOUNT_ID" || die '现有 Wrangler 授权不包含指定账户。'
  local projects_json=""
  projects_json="$(wrangler_pages pages project list --json 2> >(sanitize_stream >> "$LOG_FILE"))" || die '无法核对远端 Pages 项目；不会尝试创建或转发至其它产品。'
  print -r -- "$projects_json" | NODE_DISABLE_COMPILE_CACHE=1 "$NODE_BIN" -e 'try{const value=JSON.parse(require("node:fs").readFileSync(0,"utf8"));const rows=Array.isArray(value)?value:value.result;const found=rows.filter(x=>(x.name||x["Project Name"])===process.argv[1]);if(found.length!==1)process.exit(1);const names=found[0].domains||(found[0]["Project Domains"]||"").split(",").map(x=>x.trim());if(!names.includes(process.argv[1]+".pages.dev"))process.exit(1)}catch{process.exit(1)}' "$PAGES_PROJECT" || die '指定 Pages 项目或默认域名不存在，停止；本入口不自动创建项目。'
  log "✔ 已存在的专属 Pages 项目核对通过：${PAGES_PROJECT}"
}
# 动态读取已启用的系统静态 HTTPS 代理，不输出无关网络状态。
read_system_https_proxy() {
  local proxy_state="$(/usr/sbin/scutil --proxy 2>/dev/null)" || return 1
  local enabled="$(print -r -- "$proxy_state" | /usr/bin/awk '$1 == "HTTPSEnable" {print $3; exit}')"
  local proxy_host="$(print -r -- "$proxy_state" | /usr/bin/awk '$1 == "HTTPSProxy" {print $3; exit}')"
  local proxy_port="$(print -r -- "$proxy_state" | /usr/bin/awk '$1 == "HTTPSPort" {print $3; exit}')"
  local host_pattern='^([A-Za-z0-9.-]+|[a-fA-F0-9:]+|\[[a-fA-F0-9:]+\])$'
  local port_pattern='^[0-9]{1,5}$'
  [[ "$enabled" == 1 && "$proxy_host" =~ "$host_pattern" && "$proxy_port" =~ "$port_pattern" ]] || return 1
  (( 10#$proxy_port >= 1 && 10#$proxy_port <= 65535 )) || return 1
  if [[ "$proxy_host" == *:* && "$proxy_host" != \[*\] ]]; then
    proxy_host="[${proxy_host}]"
  fi
  print -r -- "http://${proxy_host}:${proxy_port}"
}
# 网络选择仅作用于健康检查单条 curl，默认明确禁用显式代理。
configure_health_network() {
  HEALTH_NETWORK="${JOBS_DEVICE_HEALTH_NETWORK:-direct}"
  case "$HEALTH_NETWORK" in
    direct)
      HEALTH_CURL_ARGS=(--proxy '' --noproxy '*')
      log 'ℹ API 健康检查使用直连：不注入显式代理，保留现有底层系统路由。'
      ;;
    system-proxy)
      HEALTH_PROXY_URL="$(read_system_https_proxy)" || die '没有启用有效静态 HTTPS 系统代理；不会猜测端口、启用代理或改选线路。'
      HEALTH_CURL_ARGS=(--proxy "$HEALTH_PROXY_URL" --noproxy '')
      log '⚠ 本次健康检查沿用当前系统代理，可能改变请求路径并受代理连接状态影响。'
      log "代理地址：${HEALTH_PROXY_URL}；仅传给当前健康检查 curl，不接收或记录代理凭据。"
      log '恢复：curl 结束即停止本次显式代理；系统、用户和全局环境均不修改。下次使用 direct 即不注入。'
      log '代理模式还会额外进行一次短时直连检查，并分别记录结果；代理可达不代表手机可达。'
      ;;
    *) die 'JOBS_DEVICE_HEALTH_NETWORK 仅允许 direct 或 system-proxy。' ;;
  esac
}
# 构建单独 Pages 目录，并验证标记文件以禁止意外产品转发。
build_pages_entry() {
  log "来源：${PAGES_DIR} 与 ${PROJECT_DIR}/.web-build；目标：${PROJECT_DIR}/.pages-build；不构建或发布采集 Worker。"
  run_logged '构建 Pages 薄入口' "$NODE_BIN" "${PAGES_DIR}/build-pages.mjs"
  NODE_DISABLE_COMPILE_CACHE=1 "$NODE_BIN" --input-type=module - "$PROJECT_DIR" <<'NODE'
import fs from 'node:fs';
import path from 'node:path';
const output = path.join(process.argv[2], '.pages-build');
try {
  const info = fs.lstatSync(output);
  if (!info.isDirectory() || info.isSymbolicLink()) throw new Error();
  for (const name of ['_worker.js', '_routes.json']) {
    const entry = fs.lstatSync(path.join(output, name));
    if (!entry.isFile() || entry.isSymbolicLink() || entry.nlink !== 1) throw new Error();
  }
  const routes = JSON.parse(fs.readFileSync(path.join(output, '_routes.json'), 'utf8'));
  if (routes.version !== 1 || !routes.include?.includes('/*')) throw new Error();
} catch {
  console.error('✖ Pages 专用 Worker / 路由标记无效，停止发布以避免产品转发。');
  process.exitCode = 1;
}
NODE
  (( $? == 0 )) || die 'Pages 输出未通过安全检查。'
}
# 仅部署指定 Pages 项目的 main 分支，不创建项目或操作原 Worker。
deploy_pages_entry() {
  log "来源：${PROJECT_DIR}/.pages-build；目标：Cloudflare Pages / ${PAGES_PROJECT} / main。"
  run_logged '更新已存在的 Pages 入口' wrangler_pages pages deploy "${PROJECT_DIR}/.pages-build" --project-name "$PAGES_PROJECT" --branch main
}
# 只判定 API 健康 JSON，不显示原始响应、Cookie 或令牌。
health_json_valid() {
  NODE_DISABLE_COMPILE_CACHE=1 "$NODE_BIN" -e 'try{const v=JSON.parse(require("node:fs").readFileSync(process.argv[1],"utf8"));if(v.ok!==true||v.service!=="JobsDeviceInfo"||v.database!==true)process.exit(1)}catch{process.exit(1)}' "$1"
}
# 分别验证所选网络与额外直连，失败时不伪造成功元数据。
verify_pages_health() {
  local attempt=1
  local selected_file="${RUNTIME_DIR}/health-selected.json"
  while (( attempt <= 6 )); do
    if /usr/bin/curl "${HEALTH_CURL_ARGS[@]}" --silent --fail --connect-timeout 5 --max-time 12 "${PUBLIC_URL}/api/health" > "$selected_file" 2>/dev/null && health_json_valid "$selected_file"; then
      SELECTED_HEALTHY=1
      break
    fi
    log "⚠ 所选网络 ${HEALTH_NETWORK} 的 API 健康检查 ${attempt}/6 未通过。"
    (( attempt++ ))
    /bin/sleep 2
  done
  if [[ "$HEALTH_NETWORK" == system-proxy ]]; then
    if /usr/bin/curl --proxy '' --noproxy '*' --silent --fail --connect-timeout 3 --max-time 7 "${PUBLIC_URL}/api/health" > "${RUNTIME_DIR}/health-direct.json" 2>/dev/null && health_json_valid "${RUNTIME_DIR}/health-direct.json"; then
      DIRECT_HEALTHY=1
      log '✔ 额外直连健康检查通过；此结果与代理检查分别记录。'
    else
      log '⚠ 额外短时直连健康检查未通过；不会把代理成功标成直连成功。'
    fi
  else
    DIRECT_HEALTHY="$SELECTED_HEALTHY"
  fi
  (( SELECTED_HEALTHY == 1 )) || die 'Pages 已尝试发布，但所选网络的 API 健康 JSON 未通过；保留旧部署记录，不更新入口地址。'
  log "✔ 所选网络 ${HEALTH_NETWORK} 的 API 服务与数据库健康检查通过。"
  log '健康检查不代表手机真实 UDID / IMEI 回传验收，本次不会写入真机采集已通过。'
}
# 健康通过后仅更新 Pages 专属记录、公开根站地址和文件夹内快捷方式。
save_pages_result() {
  NODE_DISABLE_COMPILE_CACHE=1 "$NODE_BIN" --input-type=module - "$PROJECT_DIR" "$ACCOUNT_ID" "$PAGES_PROJECT" "$WORKER_SERVICE" "$PUBLIC_URL" "$HEALTH_NETWORK" "$DIRECT_HEALTHY" <<'NODE'
import fs from 'node:fs';
import path from 'node:path';
const [root, account, project, worker, url, network, direct] = process.argv.slice(2);
const recordFile = path.join(root, '.pages-deployment.json');
const publicFile = path.join(root, '部署', 'Cloudflare', 'public-site.json');
const shortcutFile = path.join(root, '部署', 'MacOS', '打开线上采集站.webloc');
const files = [recordFile, publicFile, shortcutFile];
try {
  for (const file of files) {
    try {
      const info = fs.lstatSync(file);
      if (!info.isFile() || info.isSymbolicLink() || info.nlink !== 1) throw new Error('结果文件不是独立普通文件。');
    } catch (error) {
      if (error.code !== 'ENOENT') throw error;
    }
  }
  let previous = {};
  try { previous = JSON.parse(fs.readFileSync(recordFile, 'utf8')); } catch (error) { if (error.code !== 'ENOENT' && !(error instanceof SyntaxError)) throw error; }
  const record = {
    ...previous,
    pages_project: project, account_id: account, worker, project_dir: fs.realpathSync(root), url,
    deployed_at: new Date().toISOString(),
    validation: { ...(previous.validation || {}), apiHealthy: true, databaseHealthy: true, selectedNetwork: network, selectedNetworkHealthy: true, directHealthy: direct === '1', mobileVerified: false },
  };
  const flags = fs.constants.O_WRONLY | fs.constants.O_CREAT | fs.constants.O_TRUNC | fs.constants.O_NOFOLLOW;
  fs.writeFileSync(recordFile, `${JSON.stringify(record, null, 2)}\n`, { flag: flags, mode: 0o600 });
  fs.writeFileSync(publicFile, `${JSON.stringify({ url }, null, 2)}\n`, { flag: flags, mode: 0o644 });
  const escaped = url.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
  fs.writeFileSync(shortcutFile, `<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n<plist version="1.0"><dict><key>URL</key><string>${escaped}</string></dict></plist>\n`, { flag: flags, mode: 0o644 });
} catch {
  console.error('✖ Pages 健康检查已通过，但本地结果文件无法安全保存；请核对文件类型与权限。');
  process.exitCode = 1;
}
NODE
  (( $? == 0 )) || die '本地 Pages 结果保存失败，未修改原 Worker 配置。'
  log "✔ Pages 入口已验证：${PUBLIC_URL}"
  log '已更新 .pages-deployment.json、部署/Cloudflare/public-site.json 和部署/MacOS/打开线上采集站.webloc；原 Worker 记录保持。'
}
# 成功后按用户进程开关决定是否打开浏览器。
open_verified_site() {
  if [[ "${JOBS_DEVICE_NO_OPEN:-0}" != 1 ]]; then
    /usr/bin/open "$PUBLIC_URL" || log '⚠ 无法自动打开浏览器，请使用上方地址。'
  fi
  log "日志：${LOG_FILE}"
}
# 依次完成说明、归属核对、Pages 单独发布与健康验证。
main() {
  show_script_intro_and_wait "$@" # 先展示固定自述并处理只读入口与执行确认。
  initialize_runtime # 确认后创建独立日志和临时响应目录。
  check_environment # 检查本地健康依赖与 Pages 配置，不安装或升级。
  local decision
  while true; do
    decision=0
    confirm_project_ownership || decision=$?
    case "$decision" in
      10) show_script_intro_and_wait "$@" ;;
      0) break ;;
      *) return "$decision" ;;
    esac
  done
  check_remote_target # 复用现有授权并确认指定 Pages 项目已存在。
  configure_health_network # 明确单条健康请求的网络模式与恢复边界。
  build_pages_entry # 构建网页、Pages 薄入口及路由文件。
  deploy_pages_entry # 仅更新指定 Pages 项目，不发布原采集 Worker。
  verify_pages_health # 验证 API 与数据库，分别记录代理和直连结果。
  save_pages_result # 健康通过后保存 Pages 专属地址与快捷方式。
  open_verified_site # 按开关打开已验证网址并交付日志位置。
}

main "$@"
