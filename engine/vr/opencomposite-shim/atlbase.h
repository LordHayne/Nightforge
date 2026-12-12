// The two ATL smart pointers OpenComposite uses (CComPtr, CComQIPtr), for building it with mingw-w64,
// which has no ATL. Only what OpenComposite calls; written for the VR prototype (engine/vr).
#pragma once

#include <cstddef>
#include <unknwn.h>
#include <wrl/client.h>

template <class T> class CComPtr {
public:
    T *p = nullptr;

    CComPtr() = default;
    CComPtr(std::nullptr_t) {}
    CComPtr(T *other) : p(other) { if (p) p->AddRef(); }
    CComPtr(const CComPtr &other) : p(other.p) { if (p) p->AddRef(); }
    ~CComPtr() { if (p) p->Release(); }

    CComPtr &operator=(T *other) {
        if (other) other->AddRef();
        if (p) p->Release();
        p = other;
        return *this;
    }
    CComPtr &operator=(const CComPtr &other) { return *this = other.p; }
    CComPtr &operator=(std::nullptr_t) { Release(); return *this; }

    operator T *() const { return p; }
    T *operator->() const { return p; }
    T &operator*() const { return *p; }
    T **operator&() { return &p; }
    bool operator!() const { return p == nullptr; }

    void Release() {
        T *old = p;
        p = nullptr;
        if (old) old->Release();
    }
    void Attach(T *other) {
        if (p) p->Release();
        p = other;
    }
    T *Detach() {
        T *old = p;
        p = nullptr;
        return old;
    }
    template <class Q> HRESULT QueryInterface(Q **out) const { return p->QueryInterface(__uuidof(Q), reinterpret_cast<void **>(out)); }
};

template <class T> class CComQIPtr : public CComPtr<T> {
public:
    CComQIPtr() = default;
    CComQIPtr(std::nullptr_t) {}
    CComQIPtr(T *other) : CComPtr<T>(other) {}
    CComQIPtr(IUnknown *other) { if (other) other->QueryInterface(__uuidof(T), reinterpret_cast<void **>(&this->p)); }

    CComQIPtr &operator=(T *other) { CComPtr<T>::operator=(other); return *this; }
    CComQIPtr &operator=(IUnknown *other) {
        CComPtr<T>::Release();
        if (other) other->QueryInterface(__uuidof(T), reinterpret_cast<void **>(&this->p));
        return *this;
    }
    CComQIPtr &operator=(std::nullptr_t) { CComPtr<T>::Release(); return *this; }
};
