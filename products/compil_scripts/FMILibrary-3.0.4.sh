#!/bin/bash


echo "##########################################################################"
echo FMILibrary $VERSION
echo "##########################################################################"

CMAKE_OPTIONS=
CMAKE_OPTIONS+=" -DCMAKE_BUILD_TYPE=Release"
CMAKE_OPTIONS+=" -DFMILIB_INSTALL_PREFIX=${PRODUCT_INSTALL}"
CMAKE_OPTIONS+=" -DCMAKE_INSTALL_PREFIX=${PRODUCT_INSTALL}"
CMAKE_OPTIONS+=" -DOpenBLAS_DIR=${OpenBLAS_DIR}"
CMAKE_OPTIONS+=" -DFMILIB_GENERATE_DOXYGEN_DOC=OFF"

if [ "$DIST_NAME" = "macOS" ]; then
    CMAKE_OPTIONS+=" $SAT_CMAKE_OPTIONS"
fi

cd $BUILD_DIR

echo
echo "*** cmake ${CMAKE_OPTIONS} ${SOURCE_DIR}"
if ! cmake ${CMAKE_OPTIONS} ${SOURCE_DIR}; then
    echo "error on cmake"
    exit 1
fi

echo
echo "*** make ${MAKE_OPTIONS}"
if ! make ${MAKE_OPTIONS}; then
    echo "Error on make ${MAKE_OPTIONS}"
    exit 2
fi

echo
echo "*** make install"
if ! make install; then
    echo "error on make install"
    exit 3
fi

echo
echo "############## END"
