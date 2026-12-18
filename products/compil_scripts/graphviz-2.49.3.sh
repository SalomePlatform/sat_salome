#!/bin/bash

echo "##########################################################################"
echo "graphviz" $VERSION
echo "##########################################################################"

rm -rf $BUILD_DIR
mkdir $BUILD_DIR
cd $BUILD_DIR

CMAKE_OPTIONS=
# common settings
CMAKE_OPTIONS+=" -DCMAKE_INSTALL_PREFIX=${PRODUCT_INSTALL}"
CMAKE_OPTIONS+=" -DCMAKE_VERBOSE_MAKEFILE=ON"
CMAKE_OPTIONS+=" -DCMAKE_BUILD_TYPE=Release"
CMAKE_OPTIONS+=" -DENABLE_BUILD_SHARED=ON"
CMAKE_OPTIONS+=" -DPython3_ROOT_DIR=$PYTHON_ROOT_DIR"
CMAKE_OPTIONS+=" -DPython3_EXECUTABLE=$PYTHON_ROOT_DIR/bin/python3"

if [ "$DIST_NAME" = "macOS" ]; then
    CMAKE_OPTIONS+=" $SAT_CMAKE_OPTIONS"
    export PKG_CONFIG_PATH=$LIBPNG_ROOT_DIR/lib/pkgconfig:$PIXMAN_ROOT_DIR/lib/pkgconfig:${CAIRO_ROOT_DIR}/lib/pkgconfig:$PKG_CONFIG_PATH
    CMAKE_OPTIONS+=" -DJPEG_LIBRARY=${LIBJPEG_ROOT_DIR}/lib/libjpeg.dylib"
    CMAKE_OPTIONS+=" -DJPEG_INCLUDE_DIR=${LIBJPEG_ROOT_DIR}/include"
    CMAKE_OPTIONS+=" -DCMAKE_PREFIX_PATH=${CAIRO_ROOT_DIR}"
    CMAKE_OPTIONS+=" -DCairo_INCLUDE_DIRS=${CAIRO_ROOT_DIR}/include/cairo"
    CMAKE_OPTIONS+=" -DCairo_LIBRARIES=${CAIRO_ROOT_DIR}/lib"

    # libltdl (plugin loading). Not found, CMake silently builds a dot without
    # any plugin: 'dot -c' does nothing and no output format is available
    # ('Format: "svg" not recognized. No formats found.'). It is exposed as a
    # static library by the Homebrew environment of sat (brew_env, formula
    # libtool).
    if [ ! -f "$SAT_BREW_ENV/include/ltdl.h" ] || [ ! -f "$SAT_BREW_ENV/lib/libltdl.a" ]; then
        echo "ERROR: libltdl not found in the Homebrew environment SAT_BREW_ENV=$SAT_BREW_ENV"
        echo "       (brew install libtool, then sat config <application> --brew_env)"
        exit 1
    fi
    CMAKE_OPTIONS+=" -Denable_ltdl=ON"
    CMAKE_OPTIONS+=" -DLTDL_INCLUDE_DIR=${SAT_BREW_ENV}/include"
    CMAKE_OPTIONS+=" -DLTDL_LIBRARY=${SAT_BREW_ENV}/lib/libltdl.a"
fi


echo "*** cmake" $CMAKE_OPTIONS
cmake --fresh $CMAKE_OPTIONS $SOURCE_DIR

if [ $? -ne 0 ]
then
    echo "ERROR on CMake"
    exit 1
fi

echo
echo "*** make" $MAKE_OPTIONS
make $MAKE_OPTIONS
if [ $? -ne 0 ]
then
    echo "ERROR on make"
    exit 2
fi

echo
echo "*** make install"
make install
if [ $? -ne 0 ]
then
    echo "ERROR on make install"
    exit 3
fi

export PATH=$PRODUCT_INSTALL/bin:$PATH
if [ "$DIST_NAME" = "macOS" ]; then
    # register the plugins in this installation (see GVBINDIR in graphviz.py)
    export GVBINDIR=$PRODUCT_INSTALL/lib/graphviz
fi
cd $PRODUCT_INSTALL/bin
dot -c
if [ $? -ne 0 ]
then
    echo "ERROR on configure dot -c"
    exit 4
fi

if [ "$DIST_NAME" = "macOS" ]; then
    # 'dot -c' does not fail when it registers nothing: check an output format
    if ! echo 'digraph{a->b}' | dot -Tsvg > /dev/null
    then
        echo "ERROR: dot has no svg output, no plugin registered in $GVBINDIR"
        exit 5
    fi
    echo "dot -c: $(grep -c '^libgvplugin' $GVBINDIR/config6a) plugin(s) registered in $GVBINDIR"
fi


echo
echo "########## END"
