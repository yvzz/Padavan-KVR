#!/bin/sh
# GitHub 下载加速源选择 (nvram: gh_mirror_mode, 默认 auto)
#
# 安装位置: /usr/bin/gh_proxy.sh
# 各应用脚本(tailscale/vnt/vnts/cloudflared/aliyundrive/adguardhome/caddy/npc/easytier)
# 在下载 GitHub release 文件前 source 本文件, 用 gh_sources 取得下载源序列:
#   - 加速源输出形如 "https://ghfast.top/https://github.com/" (镜像前缀 + 完整GitHub地址),
#     与脚本既有的 gh_base 拼接习惯完全兼容: url="${gh_base}owner/repo/releases/..."
#   - DIRECT 为直连哨兵
#
# 选择逻辑:
#   auto   (默认) 加速源逐个尝试 -> 直连兜底
#   direct            仅直连 GitHub
#   ghfast/v6/hk/cdn/edgeone   指定加速源优先, 其余加速源其次, 直连兜底
#
# 慢速判定由调用方完成: curl 加 --speed-limit/--speed-time, 低于阈值即中断
# 换下一个源(加速源 20KB/s 持续 10 秒, 直连放宽到 1KB/s 持续 15 秒).

gh_mirror_list="ghfast|https://ghfast.top/ v6|https://v6.gh-proxy.org/ hk|https://hk.gh-proxy.org/ cdn|https://cdn.gh-proxy.org/ edgeone|https://edgeone.gh-proxy.org/"

gh_mirrors_all() {  # $1: 需要跳过的源名(可为空)
	for _e in $gh_mirror_list ; do
		[ -n "$1" ] && [ "${_e%%|*}" = "$1" ] && continue
		echo "${_e#*|}https://github.com/"
	done
}

gh_mirrors_one() {  # $1: 源名 -> 输出该源基地址, 找不到返回非0且不输出
	for _e in $gh_mirror_list ; do
		[ "${_e%%|*}" = "$1" ] && { echo "${_e#*|}https://github.com/" ; return 0 ; }
	done
	return 1
}

gh_sources() {
	_mode="$(nvram get gh_mirror_mode 2>/dev/null)"
	[ -z "$_mode" ] && _mode="auto"
	case "$_mode" in
		direct) echo "DIRECT" ;;
		auto)   gh_mirrors_all "" ; echo "DIRECT" ;;
		*)      gh_mirrors_one "$_mode" ; gh_mirrors_all "$_mode" ; echo "DIRECT" ;;
	esac
}

# 加速源前置探测: 连得上但转发不通的失效站会卡满下载超时, 先短探测, 非 200/302 直接跳过
gh_probe() {  # $1: 完整URL; 返回0=可用
	_c="$(curl -sILk --connect-timeout 4 --max-time 6 -o /dev/null -w '%{http_code}' "$1" 2>/dev/null)"
	[ "$_c" = "200" ] || [ "$_c" = "302" ]
}
