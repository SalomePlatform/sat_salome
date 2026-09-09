#!/bin/bash

echo "##########################################################################"
echo "med" $VERSION
echo "##########################################################################"

GCC_VERSION_MAJOR=$($(which gcc) --version | head -n 1 | cut -d' ' -f3 | cut -d'.' -f1)

LINUX_DISTRIBUTION="$DIST_NAME$DIST_VERSION"

rm -rf ${BUILD_DIR}
mkdir ${BUILD_DIR}
cd $BUILD_DIR

# If Docker rootless, ensure that user can read them
if [ -f /.dockerenv ]; then
    find $SOURCE_DIR -type f -exec chmod u+rwx {} \;
fi

# In the frame of bos #46972, one can clearly see that the presence of this environment variable
# screws up the compilation of medfile.
unset SWIG_LIB

CONFIGURE_FLAGS=
CONFIGURE_FLAGS+=' --enable-mesgerr'
CONFIGURE_FLAGS+=' --enable-installtest'
CONFIGURE_FLAGS+=" --with-f90"
CONFIGURE_FLAGS+=' CFLAGS=-m64 CXXFLAGS=-m64'

if [ "$DIST_NAME" == "macOS" ]; then
    export SDKROOT="$(xcrun --show-sdk-path)"
    export CFLAGS="-isysroot $(xcrun --show-sdk-path) -m64"
    export CPPFLAGS="-isysroot $(xcrun --show-sdk-path) -m64"
    
    CONFIGURE_FLAGS+=' --enable-python=no'
#    CONFIGURE_FLAGS+=" PYTHON=$PYTHON_ROOT_DIR/bin/python3"

else
    CONFIGURE_FLAGS+=' --enable-python=yes'
fi

if [ -n "$SAT_HPC" ]; then
    export CXX=${MPI_CXX_COMPILER}
    export CC=${MPI_C_COMPILER}
    export FC=${MPI_Fortran_COMPILER}

    if [[ $(nproc) -lt 8 ]]; then
        echo "WARNING: number of procs is less than 8. Adding --oversubscribe option"
        export OMPI_MCA_rmaps_base_oversubscribe=true
    fi
else
    export F77=gfortran
fi

if [ "$SALOME_USE_64BIT_IDS" == "1" ]; then
    echo "WARNING: user requested 64 bits encoding for integers..."
    CONFIGURE_FLAGS+=' --with-med_int=long'
    FFLAGS="-g -O2 -fdefault-integer-8"
    FCFLAGS="-g -O2 -fdefault-integer-8"
    if [ "${GCC_VERSION_MAJOR}" -gt "8" ]; then
         FFLAGS+=" -fallow-argument-mismatch"
        FCFLAGS+=" -fallow-argument-mismatch"
    fi
    export FFLAGS=${FFLAGS}
    export FCFLAGS=${FCFLAGS}
else
    export FFLAGS="-g -O2 -ffixed-line-length-none"
    export FCFLAGS="-g -O2 -ffixed-line-length-none"
fi

if [ "${SAT_Python_IS_NATIVE}" != "1" ]; then
    CONFIGURE_FLAGS+=" --with-python_prefix=$PYTHON_ROOT_DIR"
fi

if [ "${SAT_hdf5_IS_NATIVE}" != "1" ]; then
    CONFIGURE_FLAGS+=" --with-hdf5=$HDF5_ROOT_DIR"
#    CONFIGURE_FLAGS+=" LDFLAGS=-Wl,-rpath,$HDF5_ROOT_DIR/lib"
else
    case $LINUX_DISTRIBUTION in
        CO*|FD*)
            CONFIGURE_FLAGS+=" --with-hdf5-include=$HDF5_ROOT_DIR/include"
            ;;
        *)
    esac
fi

if [ "$DIST_NAME" != "macOS" ] && [ "${LINUX_DISTRIBUTION}" != "DB13" ]; then
#if [ "${LINUX_DISTRIBUTION}" != "DB13" ]; then
    CONFIGURE_FLAGS+=" --with-swig=$SWIG_ROOT_DIR"
fi

echo
echo "*** configure   --prefix=$PRODUCT_INSTALL FFLAGS=\"${FFLAGS}\"   FCFLAGS=\"${FCFLAGS}\"   $CONFIGURE_FLAGS"
$SOURCE_DIR/configure --prefix=$PRODUCT_INSTALL FFLAGS="${FFLAGS}"     FCFLAGS="${FCFLAGS}"     $CONFIGURE_FLAGS

if [ $? -ne 0 ]; then
    echo "ERROR on configure"
    exit 1
fi

echo
echo "*** make" $MAKE_OPTIONS
make $MAKE_OPTIONS
if [ $? -ne 0 ]; then
    echo "ERROR on make"
    exit 2
fi

echo
echo "*** make install"
make install
if [ $? -ne 0 ]; then
    echo "ERROR on make install"
    exit 3
fi

# post-build action in case devtoolset is used
LINUX_DISTRIBUTION="$DIST_NAME$DIST_VERSION"
case $LINUX_DISTRIBUTION in
    CO7)
        if [ -n "$X_SCLS" ]
        then
            X_SCLSVALUE=$(echo $X_SCLS)
            if [  "devtoolset" =~ "$X_SCLSVALUE" ]; then
                echo "WARNING: devtoolset is installed on ${LINUX_DISTRIBUTION} - libgfortran will be embedded..."
                cp -RP /usr/lib64/libgfortran.so.5* $PRODUCT_INSTALL/lib/
            fi
        else
            echo "INFO: X_SCLS does not seem to be set. skipping..."
        fi
        ;;
    *)
        ;;
esac


#TODO: figure out which environment variable uses this dist-dir
if [ -d $PRODUCT_INSTALL/local/lib/python${PYTHON_VERSION} ]; then
    mv $PRODUCT_INSTALL/local/lib/python${PYTHON_VERSION} $PRODUCT_INSTALL/lib
fi
if [ -d $PRODUCT_INSTALL/local/bin ]; then
    mv $PRODUCT_INSTALL/local/bin/* $PRODUCT_INSTALL/bin
fi
if [ -d $PRODUCT_INSTALL/local/share ]; then
    mv $PRODUCT_INSTALL/local/share/* $PRODUCT_INSTALL/share
fi
if [ -d $PRODUCT_INSTALL/local ]; then
    rm -rf $PRODUCT_INSTALL/local
fi
if [ -d $PRODUCT_INSTALL/lib/python${PYTHON_VERSION}/dist-packages ]; then
    mv $PRODUCT_INSTALL/lib/python${PYTHON_VERSION}/dist-packages $PRODUCT_INSTALL/lib/python${PYTHON_VERSION}/site-packages
fi

if [ -f /.dockerenv ]; then
    # allow running as root on a docker
    export OMPI_ALLOW_RUN_AS_ROOT=1
    export OMPI_ALLOW_RUN_AS_ROOT_CONFIRM=1
fi

echo
echo "*** make check"
make check
if [ $? -ne 0 ]; then
    echo "ERROR on make check"
    if [ "$DIST_NAME" == "macOS" ]; then
        echo "ERROR: some tests failed! Please review them..."
    else
        exit 4
    fi
fi

echo
echo "########## END"
