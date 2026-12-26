# This script is part of the unit test mechanism for gz-tools.
if(NOT DEFINED TEST_ARGUMENT)
  set(TEST_ARGUMENT "${TEST_NAME}")
endif()

execute_process(COMMAND ruby "${GZ_SCRIPT}" "${TEST_ARGUMENT}"
  RESULT_VARIABLE TEST_RESULT
  OUTPUT_VARIABLE TEST_OUTPUT
  ERROR_VARIABLE TEST_ERROR)

# Copy failure result every time we run test so we don't accidentally use
# previous results.
execute_process(COMMAND
  ${CMAKE_COMMAND} -E copy
  "${TEST_NAME}_fail.xml.configured"
  "../test_results/${TEST_NAME}.xml"
)

set(TEST_PASSED FALSE)
if(TEST_RESULT STREQUAL "0")
  if(DEFINED EXPECTED_OUTPUT)
    # Normalize platform-specific line endings without trimming whitespace.
    string(REPLACE "\r\n" "\n" TEST_OUTPUT "${TEST_OUTPUT}")
    if(TEST_OUTPUT STREQUAL "${EXPECTED_OUTPUT}\n" AND
        TEST_ERROR STREQUAL "")
      set(TEST_PASSED TRUE)
    endif()
  elseif(TEST_OUTPUT MATCHES "Test executed" AND NOT
      (TEST_OUTPUT MATCHES "Library error" OR
       TEST_ERROR MATCHES "Library error"))
    set(TEST_PASSED TRUE)
  endif()
endif()

if(TEST_PASSED)
  execute_process(COMMAND
    ${CMAKE_COMMAND} -E copy
    "${TEST_NAME}_pass.xml.configured"
    "../test_results/${TEST_NAME}.xml"
  )
else()
  message(FATAL_ERROR "Failed test.
  Exit status: ${TEST_RESULT}
  Output: ${TEST_OUTPUT}
  Error: ${TEST_ERROR}")
endif()
