# Runs Flutter's tool_backend for CMakeLists.txt and keeps its output away from
# MSBuild.
#
# Flutter also compiles every shader of every package for Skia. If that fails it
# continues without, exits with 0 and prints the Skia messages as information.
# Those contain "error: 58: ...", and MSBuild fails any step that prints that.
# The exit code decides instead. On failure the output is shown.
execute_process(
  COMMAND "${TOOL_BACKEND}" "${PLATFORM}" "${CONFIG}"
  OUTPUT_FILE "${LOG}"
  ERROR_FILE "${LOG}"
  RESULT_VARIABLE TOOL_BACKEND_RESULT
)
if(NOT TOOL_BACKEND_RESULT EQUAL 0)
  if(EXISTS "${LOG}")
    file(READ "${LOG}" TOOL_BACKEND_OUTPUT)
    message("${TOOL_BACKEND_OUTPUT}")
  endif()
  # `flutter build` only passes on lines of the form ": error ...:".
  message("tool_backend : error : exit code ${TOOL_BACKEND_RESULT}, full output in ${LOG}")
  message(FATAL_ERROR "tool_backend failed: ${TOOL_BACKEND_RESULT}")
endif()
