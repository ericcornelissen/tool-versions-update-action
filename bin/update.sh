#!/bin/bash
# SPDX-License-Identifier: MIT

# --- Setup ------------------------------------------------------------------ #

set -o pipefail

## Inputs
exclusions=${NOT}
inclusions=${ONLY}
max_capacity=${MAX}
skips=${SKIP}

## Constants
output_name_updated_count="updated-count"
output_name_updated_tools="updated-tools"
output_name_updated_old_versions="updated-old-versions"
output_name_updated_new_versions="updated-new-versions"
output_name_updated_tools_table="updated-tools-table"
retry_delays=(15 45 90)

## State
remaining_capacity=${max_capacity}
updated_tools=""
updated_old_versions=""
updated_new_versions=""
updated_tools_table=""

# --- Import ----------------------------------------------------------------- #

bin=$(dirname "${BASH_SOURCE[0]}")

# shellcheck source=./lib/actions.sh
source "${bin}/../lib/actions.sh"
# shellcheck source=./lib/escape.sh
source "${bin}/../lib/escape.sh"

# --- Helpers ---------------------------------------------------------------- #

extend_list() {
	if [[ -z $1 ]]; then
		echo "$2"
	else
		echo "$1,$2"
	fi
}

add_to_table() {
	local table="$1"
	local tool_name="$2"
	local old_version="$3"
	local new_version="$4"

	tool_name="$(escape_markdown_table_pipes "${tool_name}")"
	old_version="$(escape_markdown_table_pipes "${old_version}")"
	new_version="$(escape_markdown_table_pipes "${new_version}")"

	if [[ -z ${table} ]]; then
		echo '|Tool|Old Version|New Version|'
		echo '|---|---|---|'
	else
		echo "${table}"
	fi

	echo "|${tool_name}|${old_version}|${new_version}|"
}

# --- Script ----------------------------------------------------------------- #

debug "initializing outputs to their default value"
set_output "${output_name_updated_count}" "0"
set_output "${output_name_updated_tools}" "${updated_tools}"
set_output "${output_name_updated_tools_table}" "${updated_tools_table}"
set_output "${output_name_updated_old_versions}" "${updated_old_versions}"
set_output "${output_name_updated_new_versions}" "${updated_new_versions}"

debug "checking if .tool-versions file exists"
if [[ ! -f ".tool-versions" ]]; then
	error "no .tool-versions file found, it must be present at the root of your project in order for this action to work"
	exit 1
fi

if [[ -z ${exclusions} ]]; then
	debug "no exclusions configured"
fi
if [[ -z ${inclusions} ]]; then
	debug "no inclusions configured"
fi
if [[ -z ${skips} ]]; then
	debug "no skips configured"
fi

group_start "Updating tools"
debug "starting with update capacity: ${remaining_capacity}"

tool_versions="$(cat '.tool-versions')"

while read -r line; do
	case "${line}" in
	"")
		debug "skipping empty line"
		;;
	\#*)
		debug "skipping comment ('${line}')"
		;;
	*)
		debug "processing line ('${line}')"

		tool="$(echo "${line}" | awk '{print $1}')"

		if [[ -n ${exclusions} ]]; then
			debug "checking if ${tool} is in the exclusion input"
			if [[ ${exclusions} =~ (^|,)" "*"${tool}"" "*($|,) ]]; then
				info "skipping ${tool} because it is in the exclusion input"
				continue
			fi
		fi

		if [[ -n ${inclusions} ]]; then
			debug "checking if ${tool} is NOT in the inclusion input"
			if [[ ! ${inclusions} =~ (^|,)" "*"${tool}"" "*($|,) ]]; then
				info "skipping ${tool} because it is NOT in the inclusion input"
				continue
			fi
		fi

		info "evaluating ${tool}..."

		attempt=0
		until latest_version="$(asdf latest "${tool}")"; do
			if ((attempt >= 3)); then
				error "could not get latest version for ${tool}"
				group_end
				exit 1
			fi

			delay=$((retry_delays[attempt]))
			((attempt++))

			warn "could not get latest version for ${tool}, retrying in ${delay}s (${attempt}/3)..."
			sleep "${test_delay:-${delay}}"
		done

		current_version="$(echo "${line}" | awk '{print $2}')"
		debug "${tool} current: ${current_version}, latest: ${latest_version}"

		if [[ ${current_version} != "${latest_version}" ]]; then
			info "update available for ${tool}"

			if [[ -n ${skips} ]]; then
				debug "checking if ${tool}@${latest_version} is in the skip input"
				while read -r line; do
					case "${line}" in
					"")
						debug "skipping empty skip input line"
						;;
					*)
						debug "processing skip input line ('${line}')"

						name="$(echo "${line}" | awk '{print $1}')"
						version="$(echo "${line}" | awk '{print $2}')"
						debug "found skip mandate for ${name}@${version}"

						if [[ ${name} == "${tool}" ]] && [[ ${version} == "${latest_version}" ]]; then
							info "skipping ${name}@${version} because it is in the skip input"
							continue 2
						fi
						;;
					esac
				done <<<"${skips}"
			fi

			debug "applying ${tool}@${latest_version} locally"
			if ! asdf set "${tool}" "${latest_version}"; then
				error "could not set latest version for ${tool}"
				exit 1
			fi

			remaining_capacity=$((remaining_capacity - 1))
			debug "remaining update capacity: ${remaining_capacity}"

			debug "overriding '${output_name_updated_count}' output with new value"
			set_output "${output_name_updated_count}" "$((max_capacity - remaining_capacity))"

			debug "overriding '${output_name_updated_tools}' output with new value"
			updated_tools="$(extend_list "${updated_tools}" "${tool}")"
			set_output "${output_name_updated_tools}" "${updated_tools}"

			debug "overriding '${output_name_updated_tools_table}' output with new value"
			updated_tools_table="$(add_to_table "${updated_tools_table}" "${tool}" "${current_version}" "${latest_version}")"
			set_output "${output_name_updated_tools_table}" "${updated_tools_table}"

			debug "overriding '${output_name_updated_old_versions}' output with new value"
			updated_old_versions="$(extend_list "${updated_old_versions}" "${current_version}")"
			set_output "${output_name_updated_old_versions}" "${updated_old_versions}"

			debug "overriding '${output_name_updated_new_versions}' output with new value"
			updated_new_versions="$(extend_list "${updated_new_versions}" "${latest_version}")"
			set_output "${output_name_updated_new_versions}" "${updated_new_versions}"

			if [[ ${remaining_capacity} -eq 0 ]]; then
				info "finished updating after ${max_capacity} update(s)"
				break
			fi
		else
			info "no update available for ${tool}"
		fi
		;;
	esac
done <<<"${tool_versions}"

group_end
