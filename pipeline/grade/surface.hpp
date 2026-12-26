// [FICTIONAL] Contacts on the same height surface used by terrain.gd and
// relief.gdshaderinc. This is the optional CPU sampler for the 64-bit player.
// It consumes the game's original pixel buffers, never the result of a GPU read.
#pragma once

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <memory>
#include <vector>

namespace rainshadow {

struct Point {
    float x, y;

    Point operator+(Point d) const { return {x + d.x, y + d.y}; }
    Point operator-(Point d) const { return {x - d.x, y - d.y}; }
    Point operator*(float scale) const { return {x * scale, y * scale}; }
    float dot(Point d) const { return x * d.x + y * d.y; }
    float length_squared() const { return dot(*this); }
    float norm() const { return std::sqrt(length_squared()); }
};

struct Record {
    float x, y, z, w;
    Point xy() const { return {x, y}; }
    bool finite() const {
        return std::isfinite(x) && std::isfinite(y) && std::isfinite(z) && std::isfinite(w);
    }
};

struct Bytes {
    const uint8_t *base;
    int64_t size;

    template<class T> void copy_to(std::vector<T> &dest) const {
        dest.resize(size / sizeof(T));
        std::memcpy(dest.data(), base, size);
    }
};

class Surface {
    // Each edit gets one already-registered 32 m cell. Inside it, keep
    // append order at 4 m spacing. Uncut cells have no secondary allocation.
    struct Stamp {
        Record mark;
        int tile;
        double rough;
        float c = 1, sn = 0;
    };
    struct Block {
        std::array<std::vector<Stamp>, 64> bins;
    };
    std::array<std::unique_ptr<Block>, 4096> cuts;
    Point origin{};
    double grade = 0;
    bool city = false;
    std::vector<Record> network;
    std::vector<uint16_t> contours, forms;
    std::vector<uint8_t> spoil;

    // Convert the 16-bit finite signed texels once per pattern. Avoid
    // requiring any processor extension beyond the Windows x64 baseline.
    struct Half {
        std::array<float, 65536> values{};
        Half() {
            for (int i = 0; i < 32768; ++i) {
                int e = i >> 10;
                float value = std::ldexp(float((i & 1023) + (e ? 1024 : 0)), (e ? e : 1) - 25);
                values[i] = value;
                values[i | 0x8000] = -value;
            }
        }
    };
    static const Half &table() {
        static const Half numbers;
        return numbers;
    }
    static int floor_i(double a) { return int(std::floor(a)); }
    static double ramp(double a, double b, double x) {
        double t = std::clamp((x - a) / (b - a), 0., 1.);
        return t * t * (3. - 2. * t);
    }
    template<class T> static T mix(T a, T b, T t) { return a + (b - a) * t; }
    static bool valid(Point p) {
        return std::abs(p.x) < 1000000.f && std::abs(p.y) < 1000000.f;
    }
    static int cell(Point p) {
        int x = std::clamp(floor_i(p.x / 32.) + 32, 0, 63);
        int y = std::clamp(floor_i(p.y / 32.) + 32, 0, 63);
        return x + 64 * y;
    }
    static int bin(Point p) {
        return (floor_i(p.x * .25) & 7) + ((floor_i(p.y * .25) & 7) << 3);
    }
    static double to_segment(Point p, Record line) {
        Point a = line.xy(), b{line.z, line.w};
        Point d = b - a;
        float den = d.length_squared();
        float t = den > 1.e-10f ? d.dot(p - a) / den : 0.f;
        Point q = t <= 0.f ? a : (t >= 1.f ? b : a + d * t);
        return (p - q).norm();
    }
    double base(Point p) const {
        auto &half = table().values;
        auto pixel = [&](int x, int y) -> double {
            return half[contours[(x & 2047) + (y & 2047) * 2048]];
        };
        p = p + origin;
        int x = floor_i(p.x), y = floor_i(p.y);
        double u = p.x - x, v = p.y - y;
        return mix(mix(pixel(x, y), pixel(x + 1, y), u),
                   mix(pixel(x, y + 1), pixel(x + 1, y + 1), u), v) * grade;
    }
    double paved(Point p, const Record &range) const {
        double nearest = 20.;
        // Paved records alternate a line with its markings.
        for (int i = int(range.x); i < int(range.y); i += 2)
            nearest = std::min(nearest, to_segment(p, network[i]));
        if (p.length_squared() < 35.f * 35.f) {
            double r = p.norm();
            return r < 14.8 ? 14.8 - r : std::min(nearest, r - 14.8);
        }
        for (int i = int(range.z); i < int(range.w); ++i) {
            Record yard = network[i];
            Point home = yard.xy(), q = p - home;
            if (yard.w < 40.f || q.length_squared() > 48.f * 48.f) continue;
            float length = home.norm();
            Point aim = length > 0 ? Point{-home.x / length, -home.y / length} : Point{};
            double t = std::clamp((std::abs(q.dot(aim)) - 6.) / 21., 0., 1.);
            double bend = 12.1 * (1. - t*t*(3. - 2.*t));
            double slope = 12.1 * 6. / 21. * t * (1. - t);
            return std::abs((aim.x * q.y - aim.y * q.x) + bend) / std::sqrt(1. + slope*slope);
        }
        return nearest;
    }
    double verge(Point p, const Record &range) const {
        double edge = std::min(16., paved(p, range) - 3.5);
        for (int i = int(range.y); i < int(range.z); ++i)
            edge = std::min(edge, to_segment(p, network[i]) - 2.7);
        return edge;
    }
    double crossing(Point p) const {
        int u = floor_i(p.x * .25) + 64, v = floor_i(p.y * .25) + 64;
        if (u < 0 || v < 0 || u >= 128 || v >= 128) return 0.;
        Record junction = network[4096 + u + v * 128];
        if (junction.z == 0.f) return 0.;
        Point d = p - junction.xy();
        float x = std::abs(d.x) - std::fmod(junction.z, 4.f);
        float y = std::abs(d.y) - std::fmod(junction.w, 4.f);
        double value = 0.;
        if (int(junction.z * .25) & (d.x < 0.f ? 1 : 2))
            value = (1. - ramp(.965, 1.763, std::abs(x - 2.02))) * (1. - ramp(.51, 1.689, std::abs(y)));
        if (int(junction.w * .25) & (d.y < 0.f ? 1 : 2))
            value = std::max(value, (1. - ramp(.965, 1.763, std::abs(y - 2.02))) * (1. - ramp(.51, 1.689, std::abs(x))));
        return value;
    }
    double clods(Point p) const {
        Point at = p * 64.f - Point{.5f, .5f};
        int x = floor_i(at.x), y = floor_i(at.y);
        double u = at.x - x, v = at.y - y;
        auto pixel = [&](int i, int j) -> double {
            return spoil[2 * ((i & 511) + (j & 511) * 512)] / 255.f;
        };
        return mix(mix(pixel(x, y), pixel(x + 1, y), u),
                   mix(pixel(x, y + 1), pixel(x + 1, y + 1), u), v) - .5;
    }
    Point profile(Point d, int tag) const {
        if (tag & 64) std::swap(d.x, d.y);
        if (tag & 16) d.x = -d.x;
        if (tag & 32) d.y = -d.y;
        double a = (tag & 3) * 256 + 127.5 + d.x * 80.;
        double b = ((tag >> 2) & 3) * 256 + 127.5 + d.y * 80.;
        int x = floor_i(a), y = floor_i(b);
        float u = float(a - x), v = float(b - y);
        // Four adjacent RGBA half pixels. The game uses R for height
        // and B for the influence of the smaller loose clods.
        const auto &half = table().values;
        const uint16_t *row = forms.data() + (x + y * 1024) * 4;
        auto bilinear = [&](int k) {
            const auto *p = row + k;
            return mix(mix(half[p[0]], half[p[4]], u),
                       mix(half[p[4096]], half[p[4100]], u), v);
        };
        return {bilinear(0), bilinear(2)};
    }
    // [FICTIONAL] Append-only excavation layers share the ordinary
    // contact cache. Precompute angular terms once per cell, never
    // once per foot or terrain ray.
    static Point trench(Point d, const Stamp &s) {
        double x = d.x * s.c - d.y * s.sn, y = d.x * s.sn + d.y * s.c;
        double along = std::abs(x);
        if (along >= 5.16 || std::abs(y) >= 2.38) return {0,0};
        double z = y + .086 - .219*ramp(-2.91,-1.42,x) + .191*ramp(.948,2.71,x);
        double ends = 1.-ramp(3.18,5.16,along);
        double line = std::abs(z)-.117*(1.-ramp(.341,1.306,along));
        double floor_cut = 1.-ramp(.509,1.161,line);
        double lip = ramp(.78,1.25,line)*(1.-ramp(1.297,2.07,line));
        double lift = .239 + .042*std::sin(x*4.77+y*1.23) + .034*std::sin(x*7.93-y*2.04);
        if (z>0.) lift *= .761;
        double deep = 1.163-.309*(1.-ramp(-.304,-.094,z));
        return {float(ends*(lift*lip-deep*floor_cut)),float(ends*(.187*floor_cut+.94*lip))};
    }

    double relief(Point p, int index) const {
        if (!cuts[index]) return 0.;
        double depth = 0., rough = 0., channel = 0.;
        for (const Stamp &s : cuts[index]->bins[bin(p)]) {
            if (s.mark.z < 0) {
                Point pair = trench(p - s.mark.xy(), s);
                channel += double(pair.x) * s.mark.w;
                rough = std::max(rough, pair.y * s.rough);
                continue;
            }
            Point d = (p - s.mark.xy()) * s.mark.z;
            if (d.length_squared() > 2.34) continue;
            Point pair = profile(d, s.tile);
            rough = std::max(rough, pair.y * s.rough);
            depth += double(pair.x) * s.mark.w;
        }
        depth += std::clamp(channel, -1.163, .337);
        if (rough > 0.) depth += rough * .163 * clods(p);
        return std::clamp(depth, -1.85, .58);
    }

public:
    bool prepare(Point at, int64_t region, double scale, Bytes roads, Bytes land, Bytes banks, Bytes grit) {
        // Network entries occupy RGBA float pixels. Empty cells have
        // four zero offsets. Validate every range before using the table.
        const int start = region == 2 ? 4096 + 128 * 128 : 4096;
        if (!valid(at) || region < 0 || region > 4 || !std::isfinite(scale) ||
            !roads.base || roads.size < 16 * start || roads.size % 16 || roads.size > 16 * 16777216 ||
            !land.base || land.size != 2048 * 2048 * 2 ||
            !banks.base || banks.size != 1024 * 1024 * 8 ||
            !grit.base || grit.size != 512 * 512 * 2) return false;
        std::vector<Record> rows;
        roads.copy_to(rows);
        for (size_t i = 0; i < rows.size(); ++i) {
            Record r = rows[i];
            if (!r.finite()) return false;
            if (i < 4096) {
                if (!(r.x >= 0 && r.x <= r.y && r.y <= r.z && r.z <= r.w && r.w <= rows.size()) ||
                    (r.w > 0 && r.x < start) || int(r.x) != r.x || int(r.y) != r.y ||
                    int(r.z) != r.z || int(r.w) != r.w || (int(r.y - r.x) & 1)) return false;
            } else if (i < size_t(start) && (std::abs(r.z) > 16.f || std::abs(r.w) > 16.f)) return false;
        }
        table();
        origin = at;
        grade = scale;
        city = region == 2;
        network.swap(rows);
        land.copy_to(contours);
        banks.copy_to(forms);
        grit.copy_to(spoil);
        for (auto &chunk : cuts) chunk.reset();
        return true;
    }

    bool append(int64_t key, Record mark) {
        if (network.empty() || key < 0 || key >= 4096 || !mark.finite() || !valid(mark.xy()) ||
            (mark.z <= 0 && (mark.z > -1. || mark.z < -7.284 || mark.w > 1.)) ||
            mark.w <= 0) return false;
        int x = floor_i(mark.x * 8.), y = floor_i(mark.y * 8.);
        int tag = ((x * 73) ^ (y * 137) ^ ((x + y * 13) >> 3) ^ (x >> 6)) & 127;
        Stamp s{mark, tag, ramp(0., .32, mark.w)};
        if (mark.z < 0) {
            float yaw = -mark.z-1.f;
            s.c = std::cos(yaw);
            s.sn = std::sin(yaw);
            s.rough = std::min(1., 5. * mark.w);
        }
        if (!cuts[key]) cuts[key] = std::make_unique<Block>();
        Point local = mark.xy() - Point{float((key % 64 - 32) * 32), float((key / 64 - 32) * 32)};
        // Broad-phase only. The original profile test is authoritative.
        // Boundary cells also cover coordinates outside the mapped world.
        double radius = mark.z < 0 ? 6.08 : 1.53 / mark.z;
        for (int j = 0; j < 8; ++j) {
            if (key / 64 > 0 && key / 64 < 63 && std::abs(local.y - (4*j + 2)) > radius + 2.) continue;
            for (int i = 0; i < 8; ++i) {
                if (key % 64 > 0 && key % 64 < 63 && std::abs(local.x - (4*i + 2)) > radius + 2.) continue;
                cuts[key]->bins[i + 8*j].push_back(s);
            }
        }
        return true;
    }
    double depth(Point p) const { return valid(p) ? relief(p, cell(p)) : 0.; }
    double edge(Point p) const { return valid(p) && !network.empty() ? verge(p, network[cell(p)]) : 16.; }
    double height(Point p) const {
        if (!valid(p) || network.empty()) return 0.;
        int index = cell(p);
        const Record &row = network[index];
        double yard_edge = 32., bench = 0.;
        for (int i = int(row.z); i < int(row.w); ++i) {
            const Record &yard = network[i];
            double dist = double((p - yard.xy()).norm()) - yard.w;
            if (dist < yard_edge) {
                yard_edge = dist;
                bench = yard.z;
            }
        }
        double h = bench;
        if (yard_edge > 0) {
            double e = verge(p, row);
            double ground = base(p);
            if (e < 8.3) {
                ground += .11 * (1. - ramp(-3.4, .85, e));
                if (city) {
                    if (e > .05 && e < 2.42)
                        ground += (.115 - .103 * crossing(p)) * ramp(.05, .37, e) * (1. - ramp(1.85, 2.42, e));
                } else {
                    ground -= .36 * (1. - ramp(0., 1.75, std::abs(e - 2.4)));
                }
                ground += .115 * (1. - ramp(0., 2.7, std::abs(e - 5.6)));
            }
            h = mix(bench, ground, ramp(0., 30., yard_edge));
        }
        return h + relief(p, index);
    }
};

} // namespace rainshadow
