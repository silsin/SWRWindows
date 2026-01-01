# Plugin Runtime Fix for Windows
# This file addresses Windows plugin linking issues with debug runtime libraries

# Function to fix plugin runtime library issues
function(FIX_PLUGIN_RUNTIME_LIBRARY TARGET_NAME)
  if(MSVC)
    # Set the runtime library to dynamic to match Flutter framework
    set_property(TARGET ${TARGET_NAME} PROPERTY
      MSVC_RUNTIME_LIBRARY "MultiThreadedDLL$<$<CONFIG:Debug>:Debug>")
    
    # Add necessary Windows system libraries
    target_link_libraries(${TARGET_NAME} PRIVATE
      kernel32
      user32
      gdi32
      winspool
      shell32
      ole32
      oleaut32
      uuid
      comdlg32
      advapi32
      ws2_32
      winmm
      imm32
      version
      setupapi
      wininet
      crypt32
      wtsapi32
      userenv
      netapi32
      powrprof
      secur32
      shlwapi
      wbemuuid
      wintrust
      cryptnet
      dhcpcsvc
      iphlpapi
      ntdll
      psapi
      rpcrt4
      sensapi
    )
    
    # Add specific compiler flags to avoid debug runtime issues
    target_compile_options(${TARGET_NAME} PRIVATE
      /MD$<$<CONFIG:Debug>:d>
      /D_CRT_SECURE_NO_WARNINGS
      /D_CRT_NONSTDC_NO_WARNINGS
    )
    
    # Set additional preprocessor definitions
    target_compile_definitions(${TARGET_NAME} PRIVATE
      _CRT_SECURE_NO_WARNINGS
      _CRT_NONSTDC_NO_WARNINGS
      NOMINMAX
      WIN32_LEAN_AND_MEAN
    )
  endif()
endfunction()

# Apply fixes to all plugin targets
if(DEFINED FLUTTER_PLUGIN_LIST)
  foreach(plugin ${FLUTTER_PLUGIN_LIST})
    if(TARGET ${plugin}_plugin)
      FIX_PLUGIN_RUNTIME_LIBRARY(${plugin}_plugin)
    endif()
  endforeach()
endif()

