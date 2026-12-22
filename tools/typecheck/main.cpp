// antcheck: Luau type checker for this repo's Rojo layout.
// usage: antcheck --defs roblox.d.luau [--new-solver] MOUNT=DIR ... [-- only/these/paths ...]
//   MOUNT is the instance path a source dir maps to, e.g. ReplicatedStorage/Shared=src/shared
#include "Luau/BuiltinDefinitions.h"
#include "Luau/ConfigResolver.h"
#include "Luau/Error.h"
#include "Luau/FileResolver.h"
#include "Luau/Frontend.h"
#include "Luau/ModuleResolver.h"
#include "Luau/Parser.h"
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <map>
#include <regex>
#include <sstream>
namespace fs = std::filesystem;
static std::string slurp(const std::string& p) { std::ifstream f(p, std::ios::binary); std::stringstream s; s << f.rdbuf(); return s.str(); }

struct Resolver : Luau::FileResolver {
    std::map<std::string, std::string> files; // module path -> file path
    std::optional<Luau::SourceCode> readSource(const Luau::ModuleName& n) override {
        auto it = files.find(n);
        if (it == files.end()) return std::nullopt;
        std::string s = slurp(it->second);
        // Studio types these by their literal argument (GetService is `any` in our patched defs); plain Analysis doesn't, so add the cast.
        static const std::regex svc(R"rx(game:GetService\("(?!(?:ReplicatedStorage|ServerScriptService|StarterPlayer)")(\w+)"\))rx");
        static const std::regex inst(R"rx(Instance\.new\("(\w+)"\))rx");
        // `Enum.Material` as a type annotation is `EnumMaterial` in the definitions
        static const std::regex enumType(R"rx((:\s*|<|\{ *|\| *)Enum\.(\w+)(?![\w.]))rx");
        s = std::regex_replace(s, enumType, "$1Enum$2");
        s = std::regex_replace(s, svc, "((game::any)::$1)");
        s = std::regex_replace(s, inst, "((nil::any)::$1)");
        return Luau::SourceCode{s, Luau::SourceCode::Module};
    }
    static std::string join(const std::string& a, const std::string& b) { return a.empty() ? b : a + "/" + b; }
    std::optional<Luau::ModuleInfo> resolveModule(const Luau::ModuleInfo* ctx, Luau::AstExpr* e, const Luau::TypeCheckLimits&) override {
        if (auto g = e->as<Luau::AstExprGlobal>()) {
            if (g->name == "script") return ctx ? std::optional(*ctx) : std::nullopt;
            if (g->name == "game") return Luau::ModuleInfo{""};
            return std::nullopt;
        }
        if (!ctx) return std::nullopt;
        if (auto i = e->as<Luau::AstExprIndexName>()) {
            if (i->index == "Parent") { auto p = ctx->name.rfind('/'); return Luau::ModuleInfo{p == std::string::npos ? "" : ctx->name.substr(0, p)}; }
            return Luau::ModuleInfo{join(ctx->name, i->index.value)};
        }
        if (auto i = e->as<Luau::AstExprIndexExpr>())
            if (auto s = i->index->as<Luau::AstExprConstantString>()) return Luau::ModuleInfo{join(ctx->name, std::string(s->value.data, s->value.size))};
        if (auto c = e->as<Luau::AstExprCall>(); c && c->self && c->args.size >= 1)
            if (auto s = c->args.data[0]->as<Luau::AstExprConstantString>()) return Luau::ModuleInfo{join(ctx->name, std::string(s->value.data, s->value.size))};
        return std::nullopt;
    }
    std::string getHumanReadableModuleName(const Luau::ModuleName& n) const override { auto it = files.find(n); return it == files.end() ? n : it->second; }
};
struct Conf : Luau::ConfigResolver {
    Luau::Config c;
    Conf() { c.mode = Luau::Mode::Strict; c.enabledLint.setDefaults(); c.enabledLint.disableWarning(Luau::LintWarning::Code_LocalShadow); }
    const Luau::Config& getConfig(const Luau::ModuleName&, const Luau::TypeCheckLimits&) const override { return c; }
};
int main(int argc, char** argv) {
    std::string defs; bool old = true; std::vector<std::string> only; Resolver r; bool rest = false;
    for (int i = 1; i < argc; i++) {
        std::string a = argv[i];
        if (rest) { only.push_back(a); continue; }
        if (a == "--") { rest = true; continue; }
        if (a == "--defs") { defs = argv[++i]; continue; }
        if (a == "--new-solver") { old = false; continue; }
        auto eq = a.find('='); std::string mount = a.substr(0, eq), dir = a.substr(eq + 1);
        if (!fs::exists(dir)) continue;
        for (auto& f : fs::recursive_directory_iterator(dir)) {
            if (!f.is_regular_file() || f.path().extension() != ".luau") continue;
            std::string rel = fs::relative(f.path(), dir).generic_string();
            rel = rel.substr(0, rel.size() - 5);
            for (std::string suf : {".server", ".client"}) if (rel.size() > suf.size() && rel.compare(rel.size() - suf.size(), suf.size(), suf) == 0) rel = rel.substr(0, rel.size() - suf.size());
            if (rel == "init") rel = ""; else if (rel.size() > 5 && rel.compare(rel.size() - 5, 5, "/init") == 0) rel = rel.substr(0, rel.size() - 5);
            r.files[rel.empty() ? mount : mount + "/" + rel] = f.path().generic_string();
        }
    }
    Conf conf; Luau::FrontendOptions fo; fo.runLintChecks = true; fo.retainFullTypeGraphs = false;
    Luau::Frontend fe(&r, &conf, fo);
    fe.setLuauSolverMode(old ? Luau::SolverMode::Old : Luau::SolverMode::New);
    Luau::unfreeze(fe.globals.globalTypes);
    Luau::registerBuiltinGlobals(fe, fe.globals);
    if (!defs.empty()) {
        auto res = fe.loadDefinitionFile(fe.globals, fe.globals.globalScope, slurp(defs), "@roblox", false);
        if (!res.success) {
            for (auto& e : res.parseResult.errors) fprintf(stderr, "defs:%u: %s\n", e.getLocation().begin.line + 1, e.what());
            if (res.module) for (auto& e : res.module->errors) fprintf(stderr, "defs:%u: %s\n", e.location.begin.line + 1, Luau::toString(e).c_str());
        }
    }
    Luau::freeze(fe.globals.globalTypes);
    int errors = 0;
    for (auto& [name, path] : r.files) {
        if (!only.empty()) { bool m = false; for (auto& o : only) if (path.find(o) != std::string::npos) m = true; if (!m) continue; }
        try {
            Luau::CheckResult cr = fe.check(name);
            for (auto& e : cr.errors) if (e.moduleName == name) { errors++; printf("%s:%u:%u: %s\n", path.c_str(), e.location.begin.line + 1, e.location.begin.column + 1, Luau::toString(e, {&r}).c_str()); }
            for (auto& w : cr.lintResult.errors) { errors++; printf("%s:%u: lint: %s\n", path.c_str(), w.location.begin.line + 1, w.text.c_str()); }
            for (auto& w : cr.lintResult.warnings) { errors++; printf("%s:%u: lint %s: %s\n", path.c_str(), w.location.begin.line + 1, Luau::LintWarning::getName(w.code), w.text.c_str()); }
        } catch (const std::exception& e) { errors++; printf("%s: internal: %s\n", path.c_str(), e.what()); }
    }
    printf("%d problem(s) in %zu file(s)\n", errors, r.files.size());
    return errors ? 1 : 0;
}
