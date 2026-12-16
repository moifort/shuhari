import ApolloAPI

/// Bridges the generated `ShuhariGraphQL.CoverSource` to the app's `CoverSource`. A
/// source this build does not know is read as a generated picture: labelling a real
/// photo "illustration" is a smaller lie than the reverse.
extension CoverSource {
    init(graphql: GraphQLEnum<ShuhariGraphQL.CoverSource>) {
        switch graphql {
        case .case(.attempt): self = .attempt
        case .case(.recipe): self = .recipe
        default: self = .illustration
        }
    }
}

extension Cover {
    init?(source: GraphQLEnum<ShuhariGraphQL.CoverSource>, url: String?, thumbnailUrl: String?) {
        guard let photo = PhotoRef(link: url ?? thumbnailUrl, thumbnailLink: thumbnailUrl) else {
            return nil
        }
        self.init(source: CoverSource(graphql: source), photo: photo)
    }
}

extension PhotoUpload {
    var graphQLInput: ShuhariGraphQL.PhotoInput {
        ShuhariGraphQL.PhotoInput(image: image, thumbnail: thumbnail)
    }
}
