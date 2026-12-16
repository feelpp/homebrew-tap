class Feelpp < Formula
  desc "Finite element library for solving partial differential equations"
  homepage "https://feelpp.org/"
  url "https://github.com/feelpp/feelpp/archive/9133d6399489f879d97c7ec5df817493120c2fd0.tar.gz"
  version "0.112.0.20261216"
  sha256 "0aefc4cb8a2bfb382c2397bed69166bee23ad95f7a6f27d57538ce85865b4e92"
  license "LGPL-3.0-or-later"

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

  # These revisions match the core submodules in the pinned source tree.
  resource "bvh" do
    url "https://github.com/feelpp/bvh/archive/327b67b1d8d798e4dab1686b0dd022a1e0cbcefe.tar.gz"
    sha256 "59b3bd92ef6a9321addb15d4eb5c89dc878733f597170db6027763acf22ecca3"
  end

  resource "cpr" do
    url "https://github.com/feelpp/cpr/archive/da40186618909b1a7363d4e4495aa899c6e0eb75.tar.gz"
    sha256 "6a704a73a961a5a9616b3e12edef178d41649d77df26fca7d3d3dfa3dd28b0c4"
  end

  resource "hana" do
    url "https://github.com/feelpp/hana/archive/26c11a1285db1a96bdb5f89989e1566f69b9dadd.tar.gz"
    sha256 "16b25b69488040109f69e68c6f296a545adca6412383cf6a3788383ea21cdcf0"
  end

  resource "indicators" do
    url "https://github.com/feelpp/indicators/archive/6c92efc8b7b23c47be35d4fbb9d022a25c606204.tar.gz"
    sha256 "49301062794af61eb78c9f8930341e3a2f5901fa43b7ec80f6f05a3460e321ee"
  end

  resource "kwsys" do
    url "https://github.com/feelpp/kwsys/archive/b096e037b05fe8bece43953576ffa319b6579ab4.tar.gz"
    sha256 "5d3a5a312f852af7b136a14cf948b511ac8d1d8f93579063cb7e371a7c921c18"
  end

  resource "nanoflann" do
    url "https://github.com/feelpp/nanoflann/archive/418ba1893adfbd1fdef3df81446a1bb58fe5321a.tar.gz"
    sha256 "7743ecd15a941f9cc50569e18b82a2d3eb234555683bd8547f4a30d7e3efcf4e"
  end

  resource "napp" do
    url "https://github.com/vincentchabannes/napp/archive/8184b0896f758126b1cb8a76a2798e3575de42ff.tar.gz"
    sha256 "01ae1fec1f12882279adca6dc0b0521a2390c6d6de86355a26b3d81a45fac860"
  end

  resource "range-v3" do
    url "https://github.com/feelpp/range-v3/archive/4161dea637b04f1dc14b89ddece86d7a69752d52.tar.gz"
    sha256 "a1308f5e21ff534daf5d615808a782d077cf7cc3e10426d00fc50b673b8500f8"
  end

  resource "spdlog" do
    url "https://github.com/feelpp/spdlog/archive/486b55554f11c9cccc913e11a87085b2a91f706f.tar.gz"
    sha256 "d2fef585c9879dd239dc498e2e8a1e22982b3ed67b2d14e78622b7ef25bdfdfa"
  end

  resource "tabulate" do
    url "https://github.com/feelpp/tabulate/archive/0a7f224b68d07ea70913f807f9641b65fefe8008.tar.gz"
    sha256 "aafe58cc5ee7f70b3b916efb8de190cea71c255e8d3089a8425ef92dca72c265"
  end

  deny_network_access! :build

  def install
    resources.each do |resource|
      path = resource.name
      path = "boost/hana" if path == "hana"
      resource.stage buildpath/"feelpp/contrib"/path
    end
    cp "packaging/homebrew/napp.LICENSE", "feelpp/contrib/napp/LICENSE"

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
      -DCMAKE_PROJECT_Feel++_INCLUDE=#{buildpath}/packaging/homebrew/ci/parallelism.cmake
      -DGINAC_PYTHON_EXECUTABLE=#{formula_opt_bin("python@3.11")}/python3.11
      -DHDF5_NO_FIND_PACKAGE_CONFIG_FILE=ON
    ]
    args << "-DCMAKE_CXX_FLAGS=-isystem #{formula_opt_include("eigen")}/eigen3/unsupported"
    system "cmake", "-S", ".", "-B", "build", "-G", "Ninja", "-C", "packaging/homebrew/core.cmake",
           *std_cmake_args, *args

    # A single mesh tool can use more than 5 GiB on Apple Silicon.
    system "cmake", "--build", "build", "--target", "feelpp", "--parallel", [ENV.make_jobs, 2].min.to_s
    system "cmake", "--build", "build", "--parallel", "1"
    system "cmake", "--install", "build"
  end

  test do
    # Homebrew pads a shorter prefix with slashes when relocating a bottle.
    reported_prefix = shell_output("#{bin}/feelpp_info")[/^\s*prefix: "([^"]+)"\s*$/, 1]
    assert_equal prefix.to_s, reported_prefix&.squeeze("/")
    assert_path_exists bin/"feelpp_excompiler"
    assert_path_exists include/"feelpp/excompiler/ginac-extern-math.h"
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
