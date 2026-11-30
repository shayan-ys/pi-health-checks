#!/usr/bin/env bats

load ../test_helper/common
load ../test_helper/bats-support/load
load ../test_helper/bats-assert/load

setup() { setup_pi_health; }

# Print N kernel undervoltage lines, as `journalctl -k -o cat` would.
events() {
  local i
  for (( i = 0; i < $1; i++ )); do printf 'hwmon hwmon1: Undervoltage detected!\nhwmon hwmon1: Voltage normalised\n'; done
}

@test "skips with rc 0 when vcgencmd missing" {
  rm -f "$MOCK_BIN/vcgencmd"
  run run_check check-undervoltage.sh
  assert_success
}

@test "passes with no events" {
  mock_set vcgencmd "throttled=0x0" 0
  run run_check check-undervoltage.sh
  assert_success
  assert_output --partial "0 undervoltage events in 60 min"
}

@test "passes when currently undervolted but events are rare" {
  mock_set vcgencmd "throttled=0x50005" 0
  mock_set journalctl "$(events 9)" 0
  run run_check check-undervoltage.sh
  assert_success
  assert_output --partial "9 undervoltage events in 60 min"
}

@test "fails when the window holds MAX_EVENTS events" {
  mock_set vcgencmd "throttled=0x50000" 0
  mock_set journalctl "$(events 10)" 0
  run run_check check-undervoltage.sh
  assert_failure
  assert_output --partial "10 undervoltage events in 60 min"
}

@test "honours MAX_EVENTS and WINDOW_MIN from the environment" {
  mock_set vcgencmd "throttled=0x50000" 0
  mock_set journalctl "$(events 3)" 0
  WINDOW_MIN=120 MAX_EVENTS=3 run run_check check-undervoltage.sh
  assert_failure
  assert_output --partial "3 undervoltage events in 120 min"
}

@test "passes when journalctl fails" {
  mock_set vcgencmd "throttled=0x0" 0
  mock_set journalctl "" 1
  run run_check check-undervoltage.sh
  assert_success
}
