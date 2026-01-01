# Windows API Fix for Flutter Plugins
# This file addresses missing Windows API headers in Flutter plugins

# Function to apply Windows API fixes to a target
function(APPLY_WINDOWS_API_FIX TARGET_NAME)
  if(MSVC)
    # Add Windows API headers
    target_compile_definitions(${TARGET_NAME} PRIVATE
      WIN32_LEAN_AND_MEAN
      NOMINMAX
      _WIN32_WINNT=0x0A00
      WINVER=0x0A00
      UNICODE
      _UNICODE
    )
    
    # Add necessary Windows libraries
    target_link_libraries(${TARGET_NAME} PRIVATE
      shell32
      oleaut32
      ole32
      user32
      kernel32
    )
    
    # Add include directories for Windows headers
    target_include_directories(${TARGET_NAME} PRIVATE
      ${CMAKE_SYSTEM_INCLUDE_PATH}
    )
  endif()
endfunction()

# Apply fixes to all plugin targets
if(DEFINED FLUTTER_PLUGIN_LIST)
  foreach(plugin ${FLUTTER_PLUGIN_LIST})
    if(TARGET ${plugin}_plugin)
      APPLY_WINDOWS_API_FIX(${plugin}_plugin)
    endif()
  endforeach()
endif()
