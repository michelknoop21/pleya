# Runs Flutter's tool_backend and hides its output from MSBuild, which reads a
# shader warning with "error" in it as a failed step. The exit code decides.
execute_process(
  COMMAND "${TOOL_BACKEND}" "${PLATFORM}" "${CONFIG}"
  OUTPUT_FILE "${LOG}" ERROR_FILE "${LOG}" RESULT_VARIABLE result)
if(NOT result EQUAL 0)
  file(READ "${LOG}" output)
  message("${output}")
  message(FATAL_ERROR "tool_backend failed: ${result}")
endif()
