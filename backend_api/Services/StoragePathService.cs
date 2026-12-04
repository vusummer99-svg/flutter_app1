using System;
using System.IO;
using Microsoft.AspNetCore.Hosting;
using Microsoft.Extensions.Configuration;

namespace HealthCareApi.Services;

public interface IStoragePathService
{
    string CapDir { get; }
    string HoaDonDir { get; }
    string NhapDir { get; }
}

/// <summary>
/// Resolves centralized storage directories from appsettings.json (StoragePaths),
/// falling back to workspace-local storage/ folders when a configured drive does not exist.
/// </summary>
public class StoragePathService : IStoragePathService
{
    private readonly string _contentRoot;
    private readonly string _projectRoot;

    public string CapDir { get; }
    public string HoaDonDir { get; }
    public string NhapDir { get; }

    public StoragePathService(IConfiguration configuration, IWebHostEnvironment env)
    {
        _contentRoot = env.ContentRootPath;
        var parent = Directory.GetParent(_contentRoot)?.FullName;
        _projectRoot = !string.IsNullOrEmpty(parent) &&
                       (Directory.Exists(Path.Combine(parent, "frontend_mobile")) ||
                        File.Exists(Path.Combine(parent, "webcam_server.py")))
            ? parent
            : _contentRoot;

        CapDir = ResolveDirectory(configuration["StoragePaths:CapDir"], "cap");
        HoaDonDir = ResolveDirectory(configuration["StoragePaths:HoaDonDir"], "hoadon");
        NhapDir = ResolveDirectory(configuration["StoragePaths:NhapDir"], "nhap");
    }

    private string ResolveDirectory(string? configuredPath, string fallbackFolderName)
    {
        var fallbackDir = Path.Combine(_projectRoot, "storage", fallbackFolderName);

        if (string.IsNullOrWhiteSpace(configuredPath))
        {
            Directory.CreateDirectory(fallbackDir);
            return fallbackDir;
        }

        var trimmed = configuredPath.Trim();
        var isWindowsDrivePath = trimmed.Length >= 2 && char.IsLetter(trimmed[0]) && trimmed[1] == ':';

        if (isWindowsDrivePath)
        {
            if (!OperatingSystem.IsWindows())
            {
                Directory.CreateDirectory(fallbackDir);
                return fallbackDir;
            }

            var root = Path.GetPathRoot(trimmed);
            if (!string.IsNullOrEmpty(root) && Directory.Exists(root))
            {
                try
                {
                    var full = Path.GetFullPath(trimmed);
                    Directory.CreateDirectory(full);
                    return full;
                }
                catch
                {
                    // Fall back to local storage if configured drive/path cannot be created.
                }
            }

            Directory.CreateDirectory(fallbackDir);
            return fallbackDir;
        }

        try
        {
            var resolved = Path.IsPathRooted(trimmed)
                ? Path.GetFullPath(trimmed)
                : Path.GetFullPath(Path.Combine(_contentRoot, trimmed));
            Directory.CreateDirectory(resolved);
            return resolved;
        }
        catch
        {
            Directory.CreateDirectory(fallbackDir);
            return fallbackDir;
        }
    }
}
