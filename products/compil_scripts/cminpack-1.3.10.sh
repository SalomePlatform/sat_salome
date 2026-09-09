#!/bin/bash                                                                                                                                                                              

echo "##########################################################################"
echo "$PRODUCT_NAME $VERSION"
echo "##########################################################################"

CMAKE_OPTIONS=""

if [-n "$SAT_HPC" ] && [ -n "$MPI_ROOT_DIR" ]; then
    echo "WARNING: setting CC and CXX environment variables and target MPI wrapper"
    CMAKE_OPTIONS+=" -DCMAKE_CXX_COMPILER:STRING=${MPI_CXX_COMPILER}"
    CMAKE_OPTIONS+=" -DCMAKE_C_COMPILER:STRING=${MPI_C_COMPILER}"
fi

if [ "$DIST_NAME" = "macOS" ]; then
    CMAKE_OPTIONS+=" $SAT_CMAKE_OPTIONS"
fi

CMAKE_OPTIONS+=" -DCMAKE_INSTALL_PREFIX:STRING=${PRODUCT_INSTALL}"
if [ -n "$SAT_DEBUG" ]; then
    CMAKE_OPTIONS+=" -DCMAKE_BUILD_TYPE:STRING=Debug"
else
    CMAKE_OPTIONS+=" -DCMAKE_BUILD_TYPE:STRING=Release"
fi

CMAKE_OPTIONS+=" -DUSE_BLAS=ON"
CMAKE_OPTIONS+=" -DCMINPACK_PRECISION=d"
CMAKE_OPTIONS+=" -DUSE_FPIC=ON"
CMAKE_OPTIONS+=" -DBUILD_SHARED_LIBS=ON"
CMAKE_OPTIONS+=" -DBUILD_EXAMPLES=OFF"
CMAKE_OPTIONS+=" -DCMAKE_INSTALL_LIBDIR:STRING=lib"

libExtension=so
if [ "$DIST_NAME" = "macOS" ]; then
    libExtension=dylib
fi

# OpenBLAS
if [ -n "$OPENBLAS_ROOT_DIR" ] && [ "${SAT_openblas_IS_NATIVE}" != "1" ]; then
    CMAKE_OPTIONS+=" -DOpenBLAS_DIR=${OpenBLAS_DIR}"
    CMAKE_OPTIONS+=" -DCBLAS_LIBRARIES=$OPENBLAS_ROOT_DIR/lib/libopenblas.${libExtension}"
    CMAKE_OPTIONS+=" -DBLAS_LIBRARIES=$OPENBLAS_ROOT_DIR/lib/libopenblas.${libExtension}"
fi

# Blas/Lapack
if [ -n "$LAPACK_ROOT_DIR" ] && [ "${SAT_lapack_IS_NATIVE}" != "1" ]; then
    CMAKE_OPTIONS+=" -DLAPACK_DIR=${LAPACK_DIR}"
    CMAKE_OPTIONS+=" -DCBLAS_DIR=${CBLAS_DIR}"
    CMAKE_OPTIONS+=" -DCBLAS_LIBRARIES=$LAPACK_ROOT_DIR/lib/libcblas.${libExtension}"
    CMAKE_OPTIONS+=" -DBLAS_LIBRARIES=$LAPACK_ROOT_DIR/lib/libblas.${libExtension}"
    CMAKE_OPTIONS+=" -DCBLAS_INCLUDE_DIRS=${LAPACK_ROOT_DIR}/include "
fi

#
if [ "${SAT_lapack_IS_NATIVE}" == "1" ] || [ "${SAT_openblas_IS_NATIVE}" == "1" ]; then
	CMAKE_OPTIONS+=" -DCBLAS_INCLUDE_DIRS=/usr/include/cblas"
fi

echo
echo "*** cmake" $CMAKE_OPTIONS
cmake $CMAKE_OPTIONS $SOURCE_DIR
if [ $? -ne 0 ]
then
    echo "ERROR on cmake"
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

echo
echo "*** check installation"

if [ -d "${PRODUCT_INSTALL}/lib64" ]
then
    echo "WARNING: renaming lib64 to lib..."
    mv ${PRODUCT_INSTALL}/lib64 ${PRODUCT_INSTALL}/lib
fi

echo
echo "########## END"
