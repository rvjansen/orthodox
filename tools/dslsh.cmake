# Resolve the sibling from this repository, independent of the build directory.
# An explicit -DDSLSH= still requests the keyword-only build.
if(NOT DEFINED DSLSH)
    get_filename_component(sibling "${CMAKE_CURRENT_LIST_DIR}/../../DSL-Syntax-Highlighter" ABSOLUTE)
    if(EXISTS "${sibling}/codebuffer/dslsyntax_editor.h")
        set(DSLSH "${sibling}")
    endif()
endif()
