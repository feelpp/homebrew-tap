class Feelpp < Formula
  desc "Finite element library for solving partial differential equations"
  homepage "https://feelpp.org/"
  url "https://github.com/feelpp/feelpp/releases/download/v0.112.1/feelpp-0.112.1.tar.gz"
  sha256 "d80db3cb412f546ccb14c4587e047173c6592ff1fba1a4495e8cb438dbf1776d"
  license "LGPL-3.0-or-later"

  bottle do
    root_url "https://github.com/feelpp/homebrew-tap/releases/download/v0.112.1"
    sha256 arm64_tahoe: "e41f625dffcdf670bc85bc3034bf7b3e26fac61bfc9f4e427b7074cc39a64208"
  end

  depends_on "cmake" => [:build, :test]
  depends_on "gcc" => :build
  depends_on "llvm" => [:build, :test]
  depends_on "ninja" => :build
  depends_on "pkgconf" => [:build, :test]
  depends_on "python@3.11" => :build
  depends_on arch: :arm64
  depends_on "boost"
  depends_on "boost-mpi"
  depends_on "cln"
  depends_on "curl"
  depends_on "eigen"
  depends_on "fftw"
  depends_on "fmt"
  depends_on "gmsh"
  depends_on "hdf5-mpi"
  depends_on "libzip"
  depends_on :macos
  depends_on "metis"
  depends_on "open-mpi"
  depends_on "petsc"

  deny_network_access! :build

  def install
    # Match the memory limits in the Feel++ core build on hosted Macs.
    (buildpath/"parallelism.cmake").write <<~CMAKE
      set_property(GLOBAL APPEND PROPERTY JOB_POOLS feelpp_heavy=1)
      if(CMAKE_VERSION VERSION_LESS 4.2)
        # Older CMake versions support target pools only.
        set(CMAKE_JOB_POOL_COMPILE feelpp_heavy)
      else()
        function(limit_feelpp_compiles)
          get_target_property(directory feelpp SOURCE_DIR)
          get_target_property(sources feelpp SOURCES)
          list(FILTER sources INCLUDE REGEX "(^|/)(feeldiscr/|feelfilters/unit|feells/)")
          # Deferred calls resolve relative paths from the top-level directory.
          list(TRANSFORM sources PREPEND "${directory}/" REGEX "^[^/]")
          set_property(SOURCE ${sources} TARGET_DIRECTORY feelpp PROPERTY JOB_POOL_COMPILE feelpp_heavy)
        endfunction()
        cmake_language(DEFER CALL limit_feelpp_compiles)
      endif()
    CMAKE

    ENV["GMSH_DIR"] = formula_opt_prefix("gmsh")
    ENV["METIS_DIR"] = formula_opt_prefix("metis")
    ENV["PETSC_DIR"] = formula_opt_prefix("petsc")
    ENV["HDF5_ROOT"] = formula_opt_prefix("hdf5-mpi")
    ENV.prepend_path "CMAKE_PREFIX_PATH", formula_opt_prefix("hdf5-mpi")
    ENV.prepend_path "CMAKE_INCLUDE_PATH", formula_opt_include("llvm")/"c++/v1"
    ENV.prepend_path "PKG_CONFIG_PATH", formula_opt_lib("hdf5-mpi")/"pkgconfig"

    args = %W[
      -DCMAKE_C_COMPILER=#{formula_opt_bin("llvm")}/clang
      -DCMAKE_CXX_COMPILER=#{formula_opt_bin("llvm")}/clang++
      -DCMAKE_Fortran_COMPILER=#{formula_opt_bin("gcc")}/gfortran
      -DCMAKE_INSTALL_RPATH_USE_LINK_PATH=ON
      -DCMAKE_FIND_USE_PACKAGE_REGISTRY=OFF
      -DCMAKE_PROJECT_Feel++_INCLUDE=#{buildpath}/parallelism.cmake
      -DGINAC_PYTHON_EXECUTABLE=#{formula_opt_bin("python@3.11")}/python3.11
      -DHDF5_NO_FIND_PACKAGE_CONFIG_FILE=ON
    ]
    args << "-DCMAKE_CXX_FLAGS=-isystem #{formula_opt_include("eigen")}/eigen3/unsupported"
    system "cmake", "-S", ".", "-B", "build", "-G", "Ninja", "-C", "feelpp-core.cmake",
           *std_cmake_args, *args

    # A single mesh tool can use more than 5 GiB on Apple Silicon.
    system "cmake", "--build", "build", "--target", "feelpp", "--parallel", [ENV.make_jobs, 2].min.to_s
    system "cmake", "--build", "build", "--parallel", "1"
    system "cmake", "--install", "build"

    # Keep bundled headers under include/feelpp without shadowing standalone packages.
    rm lib/"pkgconfig/nanoflann.pc"
    rm lib/"pkgconfig/indicators.pc"
  end

  test do
    info = shell_output("#{bin}/feelpp_info")
    reported_versions = info.lines.grep(/^version string:/) { |line| line.delete_prefix("version string:").strip }
    assert_equal [version.to_s], reported_versions

    # Homebrew pads a shorter prefix with slashes when relocating a bottle.
    reported_prefix = info[/^\s*prefix: "([^"]+)"\s*$/, 1]
    assert_equal prefix.to_s, reported_prefix&.squeeze("/")
    assert_path_exists bin/"feelpp_excompiler"
    assert_path_exists include/"feelpp/excompiler/ginac-extern-math.h"
    assert_path_exists include/"feelpp/nanoflann.hpp"
    assert_path_exists include/"feelpp/indicators"
    refute_path_exists lib/"pkgconfig/nanoflann.pc"
    refute_path_exists lib/"pkgconfig/indicators.pc"
    ENV.delete("FEELPP_EXPRESSION_COMPILER_PATH")

    (testpath/"CMakeLists.txt").write <<~CMAKE
      cmake_minimum_required(VERSION 3.21)
      project(FeelppConsumer LANGUAGES CXX)
      set(CMAKE_DISABLE_FIND_PACKAGE_Python ON)
      set(CMAKE_DISABLE_FIND_PACKAGE_Python3 ON)
      set(CMAKE_DISABLE_FIND_PACKAGE_pybind11 ON)
      find_package(Feel++ CONFIG REQUIRED PATHS "#{share}/feelpp/feel/cmake/modules" NO_DEFAULT_PATH)
      add_executable(area area.cpp)
      target_link_libraries(area PRIVATE Feelpp::feelpp)
    CMAKE
    (testpath/"area.cpp").write <<~CPP
      #include <cmath>
      #include <iomanip>
      #include <iostream>

      #include <feel/feel.hpp>
      #include <feel/feelfilters/unitsquare.hpp>

      //! @test Check the unit-square area and a runtime-compiled expression with the installed core.
      int main( int argc, char** argv )
      {
          using namespace Feel;
          Environment env( _argc = argc, _argv = argv, _about = about( _name = "brew-area" ) );
          auto const mesh = unitSquare( 0.25 );
          auto const area = integrate( _range = elements( mesh ), _expr = cst( 1. ) )
                                .evaluate( true )( 0, 0 );
          auto const moment = integrate( _range = elements( mesh ), _expr = expr( "x+2*y:x:y" ) )
                                  .evaluate( true )( 0, 0 );

          // Both coordinates integrate to 1/2. Affine quadrature is exact up to roundoff.
          constexpr double tolerance = 1e-12;
          bool const passed = std::isfinite( area ) && std::abs( area - 1. ) <= tolerance
                              && std::isfinite( moment ) && std::abs( moment - 1.5 ) <= tolerance;
          if ( Environment::isMasterRank() )
          {
              std::cout << std::setprecision( 17 ) << "area=" << area
                        << " moment=" << moment
                        << " ranks=" << Environment::numberOfProcessors()
                        << ( passed ? " PASS" : " FAIL" ) << std::endl;
          }
          return passed ? 0 : 1;
      }
    CPP

    # SDK curl puts the SDK's C headers ahead of LLVM's libc++ headers.
    system "cmake", "-S", ".", "-B", "build", "-DCMAKE_BUILD_TYPE=Release",
           "-DCURL_ROOT=#{formula_opt_prefix("curl")}",
           "-DCMAKE_CXX_COMPILER=#{formula_opt_bin("llvm")}/clang++"
    system "cmake", "--build", "build"
    [1, 2].each do |ranks|
      # Feel++ stores compiled expressions under HOME, independently of the MPI size.
      run_dir = testpath/"run-#{ranks}"
      run_dir.mkpath
      ENV["HOME"] = run_dir
      output = shell_output("#{formula_opt_bin("open-mpi")}/mpirun -np #{ranks} ./build/area")
      refute_empty (run_dir/"feelppdb").glob("**/exprs/*.so")
      measurements = output.lines.grep(/^\s*(?:area|moment)=/)
      assert_equal 1, measurements.size
      assert_match(/^area=\S+ moment=\S+ ranks=#{ranks} PASS$/, measurements.first)
      puts measurements.first
    end
  end
end
