// Included before every OpenComposite source when it is built with mingw-w64 (engine/vr/build-opencomposite-vr.sh):
// what the Windows SDK and MSVC give it that mingw-w64 doesn't. Written for the VR prototype (engine/vr).
#pragma once

#ifdef __cplusplus
#include <windows.h>
#include <io.h>
#include <shlwapi.h>
#include <d3d11.h>

// logging.cpp flushes its log with fsync when it sees libstdc++; on Windows that is _commit.
static inline int fsync(int fd) { return _commit(fd); }

// The Windows SDK's d3d11.h helper (not in mingw-w64): a viewport over the mip level a render target view shows.
struct CD3D11_VIEWPORT : public D3D11_VIEWPORT {
    CD3D11_VIEWPORT(ID3D11Texture2D *texture, ID3D11RenderTargetView *view, FLOAT topLeftX = 0.0f,
                    FLOAT topLeftY = 0.0f, FLOAT minDepth = 0.0f, FLOAT maxDepth = 1.0f) {
        D3D11_TEXTURE2D_DESC textureDesc;
        texture->GetDesc(&textureDesc);
        D3D11_RENDER_TARGET_VIEW_DESC viewDesc;
        view->GetDesc(&viewDesc);
        UINT mip = 0;
        if (viewDesc.ViewDimension == D3D11_RTV_DIMENSION_TEXTURE2D) mip = viewDesc.Texture2D.MipSlice;
        if (viewDesc.ViewDimension == D3D11_RTV_DIMENSION_TEXTURE2DARRAY) mip = viewDesc.Texture2DArray.MipSlice;
        const UINT width = textureDesc.Width >> mip, height = textureDesc.Height >> mip;
        TopLeftX = topLeftX;
        TopLeftY = topLeftY;
        Width = (width ? width : 1) - topLeftX;
        Height = (height ? height : 1) - topLeftY;
        MinDepth = minDepth;
        MaxDepth = maxDepth;
    }
};
#endif
