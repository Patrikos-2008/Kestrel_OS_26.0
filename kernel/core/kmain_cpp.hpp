#pragma once
#include <cstdint>

namespace Kernel {
    // musí být externálně viditelné (ne static) a přesná signatura
    void entry(void* mb2_ptr);
}
