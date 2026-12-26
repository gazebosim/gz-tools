# Set delimiter for environment variables with multiple path values based on OS
if (WIN32)
  set(ENV_PATH_DELIMITER ";")
else()
  set(ENV_PATH_DELIMITER ":")
endif()

set(executable_name "gz")

if(WIN32)
  set(executable_name "gz.rb")
endif()

if(MSVC)

  # We always want this flag to be specified so we get standard-compliant
  # exception handling.
  # EHsc: Use standard-compliant exception handling
  add_compile_options("/EHsc")
endif()

cmake_policy(PUSH)
cmake_policy(SET CMP0042 NEW)
add_library(backward SHARED backward.cc)
target_link_libraries(backward PUBLIC Backward::Backward)
set_target_properties(backward PROPERTIES
                      CXX_STANDARD ${CMAKE_CXX_STANDARD}
                      OUTPUT_NAME ${PROJECT_NAME}-backward
                      SOVERSION ${PROJECT_VERSION_MAJOR}
                      VERSION ${PROJECT_VERSION_FULL})
cmake_policy(POP)

if(MSVC)
  # Suppress warning from vendored package
  target_compile_options(backward PUBLIC /wd4267)
  target_compile_options(backward PUBLIC /wd4996)
endif()
install (TARGETS backward
         LIBRARY DESTINATION ${LIB_INSTALL_DIR}
         ARCHIVE DESTINATION ${LIB_INSTALL_DIR}
         RUNTIME DESTINATION ${GZ_BIN_INSTALL_DIR})

#===============================================================================
# Used for the installed version.
# Compute a path relative to the bin dir so the gz script can find the backward
# library without relying on LD_LIBRARY_PATH/DYLD_LIBRARY_PATH and without
# using absolute paths (which break CMAKE_STAGING_PREFIX and relocatability).
if (NOT MSVC)
  file(RELATIVE_PATH _backward_relpath
    ${CMAKE_INSTALL_PREFIX}/${CMAKE_INSTALL_BINDIR}
    ${CMAKE_INSTALL_PREFIX}/${CMAKE_INSTALL_LIBDIR})
  set(backward_library_name ${_backward_relpath}/$<TARGET_FILE_NAME:backward>)
else()
  # On Windows, dll files are installed in `bin`, right next to the `gz`
  # executable, so there is no need to compute a relative path.
  set(backward_library_name $<TARGET_FILE_NAME:backward>)
endif()

# Two steps to create `gz`, First using `configure_file`, to interpolate cmake variables. Then
# use `file(GENERATE ...)` to use generator expressions
set(gz_script_configured ${PROJECT_BINARY_DIR}/${executable_name}_before_gen)
set(gz_script_generated ${PROJECT_BINARY_DIR}/$<CONFIG>/${executable_name})

configure_file(gz.in ${gz_script_configured})
file(GENERATE OUTPUT ${gz_script_generated} INPUT ${gz_script_configured})
install (PROGRAMS ${gz_script_generated} DESTINATION ${GZ_BIN_INSTALL_DIR})

if(WIN32)
  # On Windows also install the executable as gz
  # to permit to invoke gz via Git Bash
  # see https://github.com/gazebosim/gz-tools/issues/70
  install(PROGRAMS ${gz_script_generated} DESTINATION ${GZ_BIN_INSTALL_DIR} RENAME gz)

  # On Windows also install the gz.bat wrapper script to permit to
  # invoke gz via Command Prompt or Powershell
  install(PROGRAMS gz.bat DESTINATION ${GZ_BIN_INSTALL_DIR})
endif()

# Note: The `ign` CLI isn't installed on purpose so that v3 is co-installable with v2

#===============================================================================
# BEGIN TEST gz command
# Generate the ruby script for internal testing.
if(BUILD_TESTING)
  set(backward_library_name $<TARGET_FILE:backward>)
  set(gz_script_configured_test ${PROJECT_BINARY_DIR}/test/bin/${executable_name}_before_gen)
  set(gz_script_generated_test ${PROJECT_BINARY_DIR}/$<CONFIG>/test/bin/${executable_name})

  # Two steps to create `gz`, First using `configure_file`, to interpolate cmake variables. Then
  # use `file(GENERATE ...)` to use generator expressions
  configure_file(gz.in ${gz_script_configured_test})
  file(GENERATE OUTPUT ${gz_script_generated_test} INPUT ${gz_script_configured_test})

  set(TEST_NAME UNIT_gz_TEST)

  set(gz_library_path  "${PROJECT_SOURCE_DIR}/src/cmd${TEST_NAME}.rb")

  set(yaml_output_dir "${PROJECT_BINARY_DIR}/test/conf" )
  set(yaml_output_configured_test "${yaml_output_dir}/${TEST_NAME}.yaml.configured")
  set(yaml_output_generated_test "${yaml_output_dir}/$<CONFIG>/${TEST_NAME}.yaml")
  configure_file(
    "${TEST_NAME}.yaml.in"
    "${yaml_output_configured_test}" @ONLY)

  file(GENERATE
    OUTPUT "${yaml_output_generated_test}"
    INPUT "${yaml_output_configured_test}")

  function(add_gz_cli_test TEST_NAME)
    configure_file(
      "${PROJECT_SOURCE_DIR}/tools/junit_pass.xml.in"
      "${CMAKE_CURRENT_BINARY_DIR}/${TEST_NAME}_pass.xml.configured"
      @ONLY)

    configure_file(
      "${PROJECT_SOURCE_DIR}/tools/junit_fail.xml.in"
      "${CMAKE_CURRENT_BINARY_DIR}/${TEST_NAME}_fail.xml.configured"
      @ONLY)

    add_test(
      NAME ${TEST_NAME}
      COMMAND ${CMAKE_COMMAND}
      -DTEST_NAME=${TEST_NAME}
      -DGZ_SCRIPT=${gz_script_generated_test}
      ${ARGN}
      -P ${PROJECT_SOURCE_DIR}/cmake/run_test.cmake
    )

    set_tests_properties(
      ${TEST_NAME}
      PROPERTIES
      ENVIRONMENT "GZ_CONFIG_PATH=${yaml_output_dir}/$<CONFIG>"
    )
  endfunction()

  add_gz_cli_test(${TEST_NAME})
  add_gz_cli_test(UNIT_gz_commands_TEST
    -DTEST_ARGUMENT=--commands
    -DEXPECTED_OUTPUT=${TEST_NAME})

  if (RUBOCOP_PROGRAM)
    add_test(NAME rubocop
        COMMAND ${RUBOCOP_PROGRAM} -E -c ${CMAKE_CURRENT_SOURCE_DIR}/../tools/.rubocop.yml ${CMAKE_CURRENT_SOURCE_DIR})
  endif()
endif()
# END TEST
#==============================
