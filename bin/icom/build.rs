fn main() {
    // Only for the program: attached to the library, they would also end up in
    // Forge Host and the Arma extension.
    embed_resource::compile_for("assets/forge-icom.rc", ["forge-icom"], embed_resource::NONE)
        .manifest_optional()
        .unwrap();
}
