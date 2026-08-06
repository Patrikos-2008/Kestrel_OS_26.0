#include "kmain_cpp.hpp"

extern "C" void kmain(void* mb2_ptr) {
    Kernel::entry(mb2_ptr);
}
